import { Injectable, Logger, NotFoundException, BadRequestException, ForbiddenException } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

export function isAttendanceDeductionEnabled(value: unknown): boolean {
  if (value == null) return false;
  if (value === false || value === 0) return false;
  return !['false', '0', 'off', 'disabled', 'no'].includes(String(value).trim().toLowerCase());
}

export function calculatePayrollNet(input: {
  baseSalary: number;
  absenceDeductions: number;
  additions: number;
  otherDeductions: number;
  attendanceDeductionsEnabled: boolean;
}) {
  const appliedAbsenceDeductions = input.attendanceDeductionsEnabled ? input.absenceDeductions : 0;
  const netPayable = Math.max(0, Math.round((input.baseSalary - appliedAbsenceDeductions + input.additions - input.otherDeductions) * 100) / 100);
  return { appliedAbsenceDeductions, netPayable };
}
import { SetSalaryDto } from './dto/set-salary.dto';
import { CreateHolidayDto } from './dto/holiday.dto';
import { CreateLeaveDto } from './dto/leave.dto';
import { CreateAdjustmentDto } from './dto/adjustment.dto';
import { NotificationsService } from '../notifications/notifications.service';

export interface DailyBreakdownItem {
  date: string;
  dayOfWeek: string;
  isWeekend: boolean;
  isHoliday: boolean;
  holidayName?: string;
  isLeave: boolean;
  leaveType?: string;
  isPaidLeave: boolean;
  isFuture: boolean;
  morningAttended: boolean;
  morningTime?: string;
  morningStatus?: string;
  morningWorkMode?: string;
  morningLocation?: { lat: number; lng: number; address: string };
  afternoonAttended: boolean;
  afternoonTime?: string;
  afternoonStatus?: string;
  afternoonWorkMode?: string;
  afternoonLocation?: { lat: number; lng: number; address: string };
  status: 'present' | 'half_day' | 'missing_record' | 'confirmed_absent' | 'paid_leave' | 'unpaid_leave' | 'holiday' | 'weekend' | 'upcoming' | 'not_employed';
  presentWeight: number; // 1.0, 0.5, or 0.0
  deductionUnits: number; // 0.0, 0.5, or 1.0
  notes: string;
}

export interface SalaryCalculationResult {
  userId: string;
  userName: string;
  userEmail: string;
  department: string;
  designation: string;
  avatarUrl?: string;
  month: number;
  year: number;
  monthlyBaseSalary: number;
  currency: string;
  calendarDaysInMonth: number;
  weekendDays: number;
  holidayDays: number;
  scheduledWorkingDays: number;
  configuredPayableWorkingDays: number;
  dailySalaryRate: number;
  presentDays: number;
  attendanceDays: number;
  halfDays: number;
  paidLeaveDays: number;
  unpaidLeaveDays: number;
  missingLoginDays: number;
  confirmedAbsentDays: number;
  totalAbsenceDeductions: number;
  attendanceDeductionsEnabled: boolean;
  totalAdditions: number;
  totalPenalties: number;
  finalPayableSalary: number;
  isConfirmed: boolean;
  dailyBreakdown: DailyBreakdownItem[];
}

@Injectable()
export class SalaryService {
  private readonly logger = new Logger(SalaryService.name);

  constructor(
    private readonly db: DatabaseService,
    private readonly notifications?: NotificationsService,
  ) {}

  /**
   * Fetch employee base salary profile. Creates default if not set yet.
   * Super Admin (role = 'main_admin') is strictly exempt and has no salary records.
   */
  async getEmployeeSalary(userId: string) {
    const userRes = await this.db.query('SELECT full_name, email, department, designation, role FROM users WHERE id = $1', [userId]);
    if (!userRes.rows.length) {
      throw new NotFoundException(`User with ID ${userId} not found`);
    }
    if (userRes.rows[0].role === 'main_admin') {
      throw new BadRequestException('Super Admin is exempt from employee salary tracking');
    }

    const res = await this.db.query(
      `SELECT s.id, s.user_id, s.monthly_salary, s.currency, s.standard_working_days,
              s.effective_from::text, s.effective_to::text,
              u.full_name, u.email, u.department, u.designation
       FROM employee_salaries s
       JOIN users u ON u.id = s.user_id
       WHERE s.user_id = $1`,
      [userId],
    );

    if (res.rows.length) {
      const row = res.rows[0];
      return {
        id: row.id,
        userId: row.user_id,
        userName: row.full_name,
        userEmail: row.email,
        department: row.department,
        designation: row.designation,
        monthlySalary: parseFloat(row.monthly_salary),
        currency: row.currency || 'BDT',
        standardWorkingDays: parseInt(row.standard_working_days, 10) || 22,
        effectiveFrom: row.effective_from,
        effectiveTo: row.effective_to,
      };
    }

    // Default salary of 50000 BDT, 22 working days
    const insertRes = await this.db.query(
      `INSERT INTO employee_salaries (user_id, monthly_salary, currency, standard_working_days)
       VALUES ($1, 50000.00, 'BDT', 22)
       RETURNING id, user_id, monthly_salary, currency, standard_working_days, effective_from::text`,
      [userId],
    );

    const row = insertRes.rows[0];
    const u = userRes.rows[0];
    return {
      id: row.id,
      userId: row.user_id,
      userName: u.full_name,
      userEmail: u.email,
      department: u.department,
      designation: u.designation,
      monthlySalary: parseFloat(row.monthly_salary),
      currency: row.currency,
      standardWorkingDays: parseInt(row.standard_working_days, 10),
      effectiveFrom: row.effective_from,
      effectiveTo: null,
    };
  }

  async setEmployeeSalary(userId: string, dto: SetSalaryDto, adminId?: string) {
    const userRes = await this.db.query('SELECT role FROM users WHERE id = $1', [userId]);
    if (!userRes.rows.length) {
      throw new NotFoundException(`User with ID ${userId} not found`);
    }
    if (userRes.rows[0].role === 'main_admin') {
      throw new BadRequestException('Super Admin cannot have a salary profile');
    }

    const existing = await this.db.query('SELECT id FROM employee_salaries WHERE user_id = $1', [userId]);

    const workingDays = dto.standardWorkingDays && dto.standardWorkingDays > 0 ? dto.standardWorkingDays : 22;
    const currency = dto.currency || 'BDT';

    if (existing.rows.length) {
      await this.db.query(
        `UPDATE employee_salaries
         SET monthly_salary = $1,
             currency = $2,
             standard_working_days = $3,
             effective_from = COALESCE($4, effective_from),
             updated_at = clock_timestamp()
         WHERE user_id = $5`,
        [dto.monthlySalary, currency, workingDays, dto.effectiveFrom || null, userId],
      );
    } else {
      await this.db.query(
        `INSERT INTO employee_salaries (user_id, monthly_salary, currency, standard_working_days, created_by)
         VALUES ($1, $2, $3, $4, $5)`,
        [userId, dto.monthlySalary, currency, workingDays, adminId || null],
      );
    }

    return this.getEmployeeSalary(userId);
  }

  // --- Holidays ---
  async getHolidays(year?: number) {
    let sql = 'SELECT id, date::text, name, is_recurring FROM holidays';
    const params: any[] = [];
    if (year) {
      sql += ' WHERE EXTRACT(YEAR FROM date) = $1 OR is_recurring = TRUE';
      params.push(year);
    }
    sql += ' ORDER BY date ASC';
    const res = await this.db.query(sql, params);
    return res.rows.map((r) => ({
      id: r.id,
      date: r.date,
      name: r.name,
      isRecurring: r.is_recurring,
    }));
  }

  async addHoliday(dto: CreateHolidayDto, adminId?: string) {
    const res = await this.db.query(
      `INSERT INTO holidays (date, name, is_recurring, created_by)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (date) DO UPDATE SET name = EXCLUDED.name, is_recurring = EXCLUDED.is_recurring
       RETURNING id, date::text, name, is_recurring`,
      [dto.date, dto.name, dto.isRecurring ?? false, adminId || null],
    );
    const row = res.rows[0];
    return { id: row.id, date: row.date, name: row.name, isRecurring: row.is_recurring };
  }

  async deleteHoliday(id: string) {
    await this.db.query('DELETE FROM holidays WHERE id = $1', [id]);
    return { success: true };
  }

  // --- Leaves ---
  async getLeaveAllowances(year: number, userId?: string, reviewer?: { role: string; assignedProjectIds?: string[] }) {
    if (reviewer?.role === 'project_manager' && !userId) {
      const projects = reviewer.assignedProjectIds || [];
      if (!projects.length) return [];
      const result = await this.db.query(`SELECT a.user_id AS "userId", a.year, a.leave_type AS "leaveType", a.allowed_days AS "allowedDays"
        FROM leave_allowances a WHERE a.year = $1 AND EXISTS
        (SELECT 1 FROM project_members pm WHERE pm.user_id = a.user_id AND pm.project_id = ANY($2::uuid[]))`, [year, projects]);
      return result.rows;
    }
    const result = await this.db.query(`SELECT user_id AS "userId", year, leave_type AS "leaveType", allowed_days AS "allowedDays"
      FROM leave_allowances WHERE year = $1 AND ($2::uuid IS NULL OR user_id = $2::uuid) ORDER BY leave_type`, [year, userId || null]);
    return result.rows;
  }

  async setLeaveAllowance(body: { userId: string; year: number; leaveType: string; allowedDays: number }, actorId: string) {
    const allowedTypes = ['casual', 'sick', 'emergency', 'paid', 'unpaid', 'maternity'];
    const year = Number(body.year);
    const allowedDays = Number(body.allowedDays);
    if (!body.userId || !/^[0-9a-f]{8}-[0-9a-f-]{27,}$/i.test(body.userId) ||
        !Number.isInteger(year) || year < 2000 || year > 2100 ||
        !allowedTypes.includes(body.leaveType) || !Number.isInteger(allowedDays) || allowedDays < 0 || allowedDays > 366) {
      throw new BadRequestException('Enter a valid employee, year, leave type and allowed days');
    }
    const result = await this.db.query(`INSERT INTO leave_allowances (user_id, year, leave_type, allowed_days, updated_by)
      VALUES ($1, $2, $3, $4, $5)
      ON CONFLICT (user_id, year, leave_type) DO UPDATE SET allowed_days = EXCLUDED.allowed_days,
      updated_by = EXCLUDED.updated_by, updated_at = clock_timestamp()
      RETURNING user_id AS "userId", year, leave_type AS "leaveType", allowed_days AS "allowedDays"`,
      [body.userId, year, body.leaveType, allowedDays, actorId]);
    return result.rows[0];
  }

  async getLeaves(userId?: string, month?: number, year?: number, reviewer?: { id: string; role: string; assignedProjectIds?: string[] }) {
    let sql = `
      SELECT l.id, l.user_id, l.start_date::text, l.end_date::text, l.leave_type,
             l.reason, l.is_approved, l.status, l.created_at, l.updated_at, u.full_name, u.email, u.avatar_url
      FROM leave_records l
      JOIN users u ON u.id = l.user_id
    `;
    const conds: string[] = [];
    const params: any[] = [];
    let idx = 1;

    if (userId) {
      conds.push(`l.user_id = $${idx++}`);
      params.push(userId);
    }
    if (reviewer?.role === 'project_manager') {
      const projectIds = reviewer.assignedProjectIds || [];
      if (!projectIds.length) return [];
      conds.push(`EXISTS (SELECT 1 FROM project_members pm WHERE pm.user_id = l.user_id AND pm.project_id = ANY($${idx++}::uuid[]))`);
      params.push(projectIds);
    }
    if (year && month) {
      conds.push(`(
        (EXTRACT(YEAR FROM l.start_date) = $${idx} AND EXTRACT(MONTH FROM l.start_date) = $${idx + 1})
        OR
        (EXTRACT(YEAR FROM l.end_date) = $${idx} AND EXTRACT(MONTH FROM l.end_date) = $${idx + 1})
      )`);
      params.push(year, month);
      idx += 2;
    }

    if (conds.length) {
      sql += ' WHERE ' + conds.join(' AND ');
    }
    sql += ' ORDER BY l.start_date DESC';

    const res = await this.db.query(sql, params);
    return res.rows.map((r) => ({
      id: r.id,
      userId: r.user_id,
      userName: r.full_name,
      userEmail: r.email,
      userAvatarUrl: r.avatar_url,
      startDate: r.start_date,
      endDate: r.end_date,
      leaveType: r.leave_type,
      reason: r.reason,
      isApproved: r.is_approved,
      status: r.status,
      createdAt: r.created_at,
      updatedAt: r.updated_at,
    }));
  }

  async getLeaveById(id: string, viewer: { id: string; role: string; assignedProjectIds?: string[] }) {
    const ownerId = await this.assertLeaveCommentAccess(id, viewer);
    const leave = (await this.getLeaves(ownerId, undefined, undefined, viewer))
      .find((item) => item.id === id);
    if (!leave) throw new NotFoundException('Leave request not found');
    return leave;
  }

  async addLeave(dto: CreateLeaveDto, approvedBy?: string) {
    const res = await this.db.query(
       `INSERT INTO leave_records (user_id, start_date, end_date, leave_type, reason, is_approved, status, approved_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id, user_id, start_date::text, end_date::text, leave_type, reason, is_approved, status`,
      [dto.userId, dto.startDate, dto.endDate, dto.leaveType, dto.reason || '', dto.isApproved ?? false, dto.isApproved ? 'approved' : 'pending', dto.isApproved ? approvedBy || null : null],
    );
    const row = res.rows[0];
    const applicant = await this.db.query(
      'SELECT full_name, email, avatar_url FROM users WHERE id = $1',
      [row.user_id],
    );
    return {
      id: row.id,
      userId: row.user_id,
      startDate: row.start_date,
      endDate: row.end_date,
      leaveType: row.leave_type,
      reason: row.reason,
      isApproved: row.is_approved,
      status: row.status,
      userName: applicant.rows[0]?.full_name || '',
      userEmail: applicant.rows[0]?.email || '',
      userAvatarUrl: applicant.rows[0]?.avatar_url || null,
    };
  }

  async setLeaveDecision(id: string, approved: boolean, reviewer: { id: string; role: string; assignedProjectIds?: string[] }) {
    if (reviewer.role === 'project_manager') {
      const projects = reviewer.assignedProjectIds || [];
      const access = projects.length ? await this.db.query(
        `SELECT 1 FROM leave_records l JOIN project_members pm ON pm.user_id = l.user_id
         WHERE l.id = $1 AND pm.project_id = ANY($2::uuid[]) LIMIT 1`, [id, projects]) : { rows: [] };
      if (!access.rows.length) throw new ForbiddenException('You can review leave only for members of your assigned projects');
    }
    const result = await this.db.query(
      `UPDATE leave_records
       SET is_approved = $2, status = $3, approved_by = CASE WHEN $2 THEN $4::uuid ELSE NULL END, updated_at = NOW()
       WHERE id = $1 AND status = 'pending'
       RETURNING id, user_id, start_date::text, end_date::text, leave_type, reason, is_approved, status`,
      [id, approved, approved ? 'approved' : 'rejected', reviewer.id],
    );
    if (!result.rows.length) throw new NotFoundException('Pending leave request not found');
    const user = await this.db.query('SELECT full_name, email, avatar_url FROM users WHERE id = $1', [result.rows[0].user_id]);
    return {
      id: result.rows[0].id,
      userId: result.rows[0].user_id,
      userName: user.rows[0]?.full_name || '',
      userEmail: user.rows[0]?.email || '',
      userAvatarUrl: user.rows[0]?.avatar_url || null,
      startDate: result.rows[0].start_date,
      endDate: result.rows[0].end_date,
      leaveType: result.rows[0].leave_type,
      reason: result.rows[0].reason,
      isApproved: result.rows[0].is_approved,
      status: result.rows[0].status,
    };
  }

  async deleteLeave(id: string) {
    await this.db.query('DELETE FROM leave_records WHERE id = $1', [id]);
    return { success: true };
  }

  private async assertLeaveCommentAccess(leaveId: string, user: { id: string; role: string; assignedProjectIds?: string[] }) {
    const result = await this.db.query(
      'SELECT user_id FROM leave_records WHERE id = $1',
      [leaveId],
    );
    if (!result.rows.length) throw new NotFoundException('Leave request not found');
    const ownerId = result.rows[0].user_id as string;
    if (ownerId === user.id || ['main_admin', 'admin', 'finance', 'finance_manager'].includes(user.role)) {
      return ownerId;
    }
    if (user.role === 'project_manager') {
      const projects = user.assignedProjectIds || [];
      const access = projects.length
        ? await this.db.query(
            `SELECT 1 FROM project_members pm
             WHERE pm.user_id = $1 AND pm.project_id = ANY($2::uuid[]) LIMIT 1`,
            [ownerId, projects],
          )
        : { rows: [] };
      if (access.rows.length) return ownerId;
    }
    throw new ForbiddenException('You cannot view this leave clarification thread');
  }

  async getLeaveComments(leaveId: string, user: { id: string; role: string; assignedProjectIds?: string[] }) {
    await this.assertLeaveCommentAccess(leaveId, user);
    const result = await this.db.query(
      `SELECT c.id, c.leave_id, c.author_id,
              COALESCE(u.full_name, c.author_name) AS author_name,
              COALESCE(u.role::text, c.author_role) AS author_role,
              u.avatar_url AS author_avatar_url,
              c.comment_text, c.created_at
       FROM leave_comments c LEFT JOIN users u ON u.id = c.author_id
       WHERE c.leave_id = $1 ORDER BY c.created_at ASC`,
      [leaveId],
    );
    return result.rows.map((row) => ({
      id: row.id,
      expenseId: row.leave_id,
      leaveId: row.leave_id,
      authorId: row.author_id,
      authorName: row.author_name || 'Team Member',
      authorRole: row.author_role || 'project_member',
      authorAvatarUrl: row.author_avatar_url || null,
      comment: row.comment_text || '',
      text: row.comment_text || '',
      createdAt: row.created_at,
    }));
  }

  async addLeaveComment(leaveId: string, authorId: string, rawComment: string, user: { id: string; role: string; assignedProjectIds?: string[] }) {
    const comment = (rawComment || '').trim();
    if (!comment) throw new BadRequestException('Comment text cannot be empty');
    if (comment.length > 2000) {
      throw new BadRequestException('Clarification messages must be 2,000 characters or fewer');
    }
    const ownerId = await this.assertLeaveCommentAccess(leaveId, user);
    const leaveResult = await this.db.query(
      `SELECT l.user_id, l.start_date::text, l.end_date::text, l.leave_type, u.full_name
       FROM leave_records l JOIN users u ON u.id = l.user_id WHERE l.id = $1`,
      [leaveId],
    );
    const leave = leaveResult.rows[0];
    const authorResult = await this.db.query(
      'SELECT full_name, role, avatar_url FROM users WHERE id = $1',
      [authorId],
    );
    const author = authorResult.rows[0] || {};
    const inserted = await this.db.query(
      `INSERT INTO leave_comments (leave_id, author_id, author_name, author_role, comment_text)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, leave_id, author_id, author_name, author_role, comment_text, created_at`,
      [leaveId, authorId, author.full_name || 'Team Member', author.role || 'project_member', comment],
    );

    const recipients = new Set<string>();
    if (authorId === ownerId) {
      const reviewers = await this.db.query(
        `SELECT DISTINCT u.id
         FROM users u LEFT JOIN project_members pm ON pm.user_id = u.id
         WHERE u.is_active = TRUE AND u.id != $1
           AND (u.role IN ('main_admin', 'admin', 'finance', 'finance_manager')
                OR (u.role = 'project_manager' AND pm.project_id IS NOT NULL
                    AND EXISTS (SELECT 1 FROM project_members pma WHERE pma.user_id = $1 AND pma.project_id = pm.project_id)))`,
        [ownerId],
      );
      reviewers.rows.forEach((row) => recipients.add(row.id));
    } else {
      recipients.add(ownerId);
    }

    const preview = comment.length > 120 ? `${comment.slice(0, 117)}...` : comment;
    await Promise.all([...recipients].map((recipientId) =>
      this.notifications?.create({
        userId: recipientId,
        title: `Leave clarification: ${leave.leave_type}`,
        message: `${author.full_name || 'Team Member'}: ${preview}`,
        fullExplanation: `${author.full_name || 'Team Member'} sent a clarification message about a leave request (${leave.start_date} to ${leave.end_date}). ${comment}`,
        type: 'leave_comment',
        relatedLeaveId: leaveId,
        actorId: authorId,
        actorName: author.full_name || 'Team Member',
        actorAvatarUrl: author.avatar_url || undefined,
      }),
    ));

    const row = inserted.rows[0];
    return {
      id: row.id,
      expenseId: row.leave_id,
      leaveId: row.leave_id,
      authorId: row.author_id,
      authorName: row.author_name,
      authorRole: row.author_role,
      authorAvatarUrl: author.avatar_url || null,
      comment: row.comment_text,
      text: row.comment_text,
      createdAt: row.created_at,
    };
  }

  // --- Adjustments ---
  async getAdjustments(userId: string, month?: number, year?: number) {
    let sql = 'SELECT id, user_id, adjustment_type, amount, reason, created_at FROM salary_adjustments WHERE user_id = $1';
    const params: any[] = [userId];
    if (month && year) {
      sql += ' AND EXTRACT(MONTH FROM created_at) = $2 AND EXTRACT(YEAR FROM created_at) = $3';
      params.push(month, year);
    }
    sql += ' ORDER BY created_at DESC';
    const res = await this.db.query(sql, params);
    return res.rows.map((r) => ({
      id: r.id,
      userId: r.user_id,
      adjustmentType: r.adjustment_type,
      amount: parseFloat(r.amount),
      reason: r.reason,
      createdAt: r.created_at,
    }));
  }

  async addAdjustment(dto: CreateAdjustmentDto, adminId?: string) {
    const res = await this.db.query(
      `INSERT INTO salary_adjustments (user_id, adjustment_type, amount, reason, adjusted_by)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, user_id, adjustment_type, amount, reason, created_at`,
      [dto.userId, dto.adjustmentType, dto.amount, dto.reason, adminId || null],
    );
    return res.rows[0];
  }

  /**
   * Main calculation engine:
   * Daily Salary Rate = Monthly Salary ÷ Configured Payable Working Days
   * Final Payable Salary = Effective Base Salary − Total Unpaid Absence Deductions (+ additions - penalties)
   * Super Admin is strictly exempt from salary calculations.
   * Calculations strictly start from the employee creation date (created_at).
   */
  async calculateSalary(userId: string, month: number, year: number): Promise<SalaryCalculationResult> {
    const userRes = await this.db.query(
      'SELECT id, full_name, email, department, designation, role, created_at FROM users WHERE id = $1',
      [userId],
    );
    if (!userRes.rows.length) {
      throw new NotFoundException(`User with ID ${userId} not found`);
    }
    if (userRes.rows[0].role === 'main_admin') {
      throw new BadRequestException('Super Admin is exempt from salary calculations');
    }

    const salaryProfile = await this.getEmployeeSalary(userId);

    // Employee creation date in Asia/Dhaka (+6 hrs)
    const userCreatedAt = new Date(userRes.rows[0].created_at || new Date());
    const dhakaJoinDate = new Date(userCreatedAt.getTime() + 6 * 3600 * 1000);
    const employeeJoinDateStr = dhakaJoinDate.toISOString().split('T')[0];

    // Get all calendar days in given month
    const daysInMonth = new Date(year, month, 0).getDate();
    // Today in Asia/Dhaka
    const nowUtc = new Date();
    const dhakaNow = new Date(nowUtc.getTime() + 6 * 3600 * 1000);
    const todayIso = dhakaNow.toISOString().split('T')[0];

    // Fetch holidays in this month
    const holidays = await this.getHolidays(year);
    const holidayMap = new Map<string, string>();
    for (const h of holidays) {
      holidayMap.set(h.date, h.name);
    }

    // Fetch approved leaves covering any day in this month
    const leaves = await this.getLeaves(userId, month, year);

    // Fetch attendance records for this user in this month
    const attRes = await this.db.query(
      `SELECT id, date::text, session_type, login_time, latitude, longitude, address_text, status, notes, work_mode
       FROM attendance_records
       WHERE user_id = $1
         AND EXTRACT(MONTH FROM date) = $2
         AND EXTRACT(YEAR FROM date) = $3`,
      [userId, month, year],
    );

    const attMap: { [date: string]: { morning?: any; afternoon?: any } } = {};
    for (const row of attRes.rows) {
      if (!attMap[row.date]) attMap[row.date] = {};
      if (row.session_type === 'morning') {
        attMap[row.date].morning = row;
      } else {
        attMap[row.date].afternoon = row;
      }
    }

    // Fetch adjustments
    const adjustments = await this.getAdjustments(userId, month, year);
    let totalAdditions = 0;
    let totalPenalties = 0;
    for (const adj of adjustments) {
      if (adj.adjustmentType === 'addition' || adj.adjustmentType === 'bonus') {
        totalAdditions += adj.amount;
      } else if (adj.adjustmentType === 'deduction' || adj.adjustmentType === 'penalty') {
        totalPenalties += adj.amount;
      }
    }

    // Fetch attendance and payroll settings used for weekends and attendance deductions.
    let userWeekendDays: number[] = [5, 6]; // Default 5=Fri, 6=Sat
    // Absence deductions are opt-in. Older settings rows may not have this key;
    // treating a missing value as enabled made payroll disagree with Settings.
    let isDeductionEnabled = false;
    let deductionType: 'rate_based' | 'fixed_amount' = 'rate_based';
    let fullDayDeductionAmount = 1;
    let halfDayDeductionAmount = 0.5;
    try {
      const settingsRes = await this.db.query(
        `SELECT value FROM app_settings WHERE key = 'attendance_timing_settings'`,
      );
      if (settingsRes.rows.length > 0) {
        const settings = typeof settingsRes.rows[0].value === 'string'
          ? JSON.parse(settingsRes.rows[0].value)
          : settingsRes.rows[0].value;
        const shifts = settings?.shifts || [];
        const userShifts = settings?.userShifts || {};
        const userShiftId = userShifts[userId];
        isDeductionEnabled = isAttendanceDeductionEnabled(settings?.isDeductionEnabled);
        deductionType = settings?.deductionType === 'fixed_amount' ? 'fixed_amount' : 'rate_based';
        const configuredFullDay = Number(settings?.fullDayDeductionAmount);
        const configuredHalfDay = Number(settings?.halfDayDeductionAmount);
        if (Number.isFinite(configuredFullDay) && configuredFullDay >= 0) fullDayDeductionAmount = configuredFullDay;
        if (Number.isFinite(configuredHalfDay) && configuredHalfDay >= 0) halfDayDeductionAmount = configuredHalfDay;
        let matchedShift = shifts.find((s: any) => s.id === userShiftId);
        if (!matchedShift) {
          matchedShift = shifts.find((s: any) => s.isDefault) || shifts[0];
        }
        if (matchedShift && Array.isArray(matchedShift.weekendDays) && matchedShift.weekendDays.length > 0) {
          userWeekendDays = matchedShift.weekendDays;
        } else if (Array.isArray(settings?.weekendDays) && settings.weekendDays.length > 0) {
          userWeekendDays = settings.weekendDays;
        }
      }
    } catch (_) {}

    // Iterate through every single day of the month
    const breakdown: DailyBreakdownItem[] = [];
    let weekendCount = 0;
    let holidayCount = 0;
    let presentDays = 0;
    let halfDays = 0;
    let paidLeaveDays = 0;
    let unpaidLeaveDays = 0;
    let missingLoginDays = 0;
    let confirmedAbsentDays = 0;
    let eligibleWorkingDaysCount = 0;

    for (let day = 1; day <= daysInMonth; day++) {
      const dateObj = new Date(year, month - 1, day);
      const yyyy = year;
      const mm = String(month).padStart(2, '0');
      const dd = String(day).padStart(2, '0');
      const dateStr = `${yyyy}-${mm}-${dd}`;

      // In app/attendance system: 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat, 7=Sun
      const jsDay = dateObj.getDay(); // 0 = Sun, 1 = Mon ... 6 = Sat
      const shiftDayOfWeek = jsDay === 0 ? 7 : jsDay;
      const dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
      const dayName = dayNames[jsDay];

      // Dynamic weekend check based on shift settings
      const isWeekend = userWeekendDays.includes(shiftDayOfWeek);
      if (isWeekend) weekendCount++;

      // Check Holiday
      const isHoliday = holidayMap.has(dateStr);
      const holidayName = holidayMap.get(dateStr);
      if (isHoliday && !isWeekend) holidayCount++;

      const isFuture = dateStr > todayIso;
      const isToday = dateStr === todayIso;

      const dayAtt = attMap[dateStr] || {};
      const morningRecord = dayAtt.morning;
      const afternoonRecord = dayAtt.afternoon;

      const morningAttended = Boolean(morningRecord && morningRecord.status !== 'confirmed_absent');
      const afternoonAttended = Boolean(afternoonRecord && afternoonRecord.status !== 'confirmed_absent');

      let status: DailyBreakdownItem['status'];
      let presentWeight = 0;
      let deductionUnits = 0;
      let notes = '';
      let isLeave = false;
      let leaveType: string | undefined;
      let isPaidLeave = false;

      // Check if day is prior to employment (Employee creation date)
      if (dateStr < employeeJoinDateStr) {
        status = 'not_employed';
        presentWeight = 0.0;
        deductionUnits = 0.0;
        notes = `Prior to employment (Joined ${employeeJoinDateStr})`;
      } else if (isWeekend) {
        status = 'weekend';
        notes = 'Weekend non-working day';
      } else if (isHoliday) {
        status = 'holiday';
        notes = `Official Holiday: ${holidayName}`;
      } else {
        // Employed and regular weekday
        eligibleWorkingDaysCount++;

        // Check Leave
        for (const l of leaves) {
          if (dateStr >= l.startDate && dateStr <= l.endDate && l.isApproved) {
            isLeave = true;
            leaveType = l.leaveType;
            isPaidLeave = l.leaveType !== 'unpaid';
            break;
          }
        }

        if (isLeave) {
          if (isPaidLeave) {
            status = 'paid_leave';
            presentWeight = 1.0;
            paidLeaveDays += 1;
            notes = `Approved Paid Leave (${leaveType})`;
          } else {
            status = 'unpaid_leave';
            deductionUnits = 1.0;
            unpaidLeaveDays += 1;
            notes = `Approved Unpaid Leave (${leaveType})`;
          }
        } else if (morningAttended && afternoonAttended) {
          status = 'present';
          presentWeight = 1.0;
          presentDays += 1;
          notes = 'Full day attendance recorded';
        } else if (morningAttended || afternoonAttended) {
          status = 'half_day';
          presentWeight = 0.5;
          deductionUnits = isToday ? 0.0 : 0.5;
          if (!isToday) {
            halfDays += 1;
          }
          notes = morningAttended
            ? (isToday ? 'Morning session attended (afternoon in progress)' : 'Morning session only (Half Day)')
            : (isToday ? 'Afternoon session attended' : 'Afternoon session only (Half Day)');
        } else if (isFuture || isToday) {
          status = 'upcoming';
          notes = isToday ? 'Current workday (in progress)' : 'Scheduled working day (Upcoming)';
        } else {
          // Scheduled working day in the past with no punch
          const isExplicitlyConfirmedAbsent =
            (morningRecord && morningRecord.status === 'confirmed_absent') ||
            (afternoonRecord && afternoonRecord.status === 'confirmed_absent');

          if (isExplicitlyConfirmedAbsent) {
            status = 'confirmed_absent';
            deductionUnits = 1.0;
            confirmedAbsentDays += 1;
            notes = morningRecord?.notes || 'Confirmed Unpaid Absence';
          } else {
            status = 'missing_record';
            deductionUnits = 1.0;
            missingLoginDays += 1;
            notes = 'Missing login record (Pending HR review)';
          }
        }
      }

      breakdown.push({
        date: dateStr,
        dayOfWeek: dayName,
        isWeekend,
        isHoliday,
        holidayName,
        isLeave,
        leaveType,
        isPaidLeave,
        isFuture,
        morningAttended,
        morningTime: morningRecord?.login_time,
        morningStatus: morningRecord?.status,
        morningWorkMode: morningRecord?.work_mode,
        morningLocation: morningRecord?.latitude
          ? {
              lat: parseFloat(morningRecord.latitude),
              lng: parseFloat(morningRecord.longitude),
              address: morningRecord.address_text,
            }
          : undefined,
        afternoonAttended,
        afternoonTime: afternoonRecord?.login_time,
        afternoonStatus: afternoonRecord?.status,
        afternoonWorkMode: afternoonRecord?.work_mode,
        afternoonLocation: afternoonRecord?.latitude
          ? {
              lat: parseFloat(afternoonRecord.latitude),
              lng: parseFloat(afternoonRecord.longitude),
              address: afternoonRecord.address_text,
            }
          : undefined,
        status,
        presentWeight,
        deductionUnits: isDeductionEnabled ? deductionUnits : 0,
        notes,
      });
    }

    const scheduledWorkingDays = daysInMonth - weekendCount - holidayCount;
    const configuredPayableWorkingDays = salaryProfile.standardWorkingDays || scheduledWorkingDays || 22;

    // Daily Salary Rate = Monthly Salary ÷ Configured Payable Working Days
    const dailySalaryRate = Math.round((salaryProfile.monthlySalary / configuredPayableWorkingDays) * 100) / 100;

    let attendanceDeductions = 0;
    if (isDeductionEnabled) {
      for (const day of breakdown) {
        if (day.status === 'unpaid_leave') {
          attendanceDeductions += dailySalaryRate;
        } else if (day.status === 'missing_record' || day.status === 'confirmed_absent') {
          attendanceDeductions += deductionType === 'fixed_amount'
            ? fullDayDeductionAmount
            : fullDayDeductionAmount * dailySalaryRate;
        } else if (day.status === 'half_day' && day.deductionUnits > 0) {
          attendanceDeductions += deductionType === 'fixed_amount'
            ? halfDayDeductionAmount
            : halfDayDeductionAmount * dailySalaryRate;
        }
      }
    }
    const totalAbsenceDeductions = Math.round(attendanceDeductions * 100) / 100;

    // Base salary proration if employee joined mid-month
    const firstDayOfMonthStr = `${year}-${String(month).padStart(2, '0')}-01`;
    const lastDayOfMonthStr = `${year}-${String(month).padStart(2, '0')}-${String(daysInMonth).padStart(2, '0')}`;
    let effectiveBaseSalary = salaryProfile.monthlySalary;

    if (employeeJoinDateStr > lastDayOfMonthStr) {
      // Not yet joined this month
      effectiveBaseSalary = 0;
    } else if (employeeJoinDateStr > firstDayOfMonthStr) {
      // Joined mid-month: prorate based on eligible working days in this month
      effectiveBaseSalary = Math.round(
        (salaryProfile.monthlySalary * (eligibleWorkingDaysCount / Math.max(1, scheduledWorkingDays))) * 100,
      ) / 100;
    }

    // Keep the switch at the final net calculation boundary as well as in the
    // attendance-unit calculation, so stale/non-zero breakdowns cannot reduce pay.
    const payable = calculatePayrollNet({
      baseSalary: effectiveBaseSalary,
      absenceDeductions: totalAbsenceDeductions,
      additions: totalAdditions,
      otherDeductions: totalPenalties,
      attendanceDeductionsEnabled: isDeductionEnabled,
    });
    const finalPayableSalary = payable.netPayable;

    // Check if saved calculation exists in salary_calculations
    const calcRes = await this.db.query(
      'SELECT id, status FROM salary_calculations WHERE user_id = $1 AND month = $2 AND year = $3',
      [userId, month, year],
    );
    const isConfirmed = Boolean(calcRes?.rows?.length && calcRes.rows[0]?.status === 'confirmed');

    return {
      userId,
      userName: salaryProfile.userName,
      userEmail: salaryProfile.userEmail,
      department: salaryProfile.department,
      designation: salaryProfile.designation,
      month,
      year,
      monthlyBaseSalary: salaryProfile.monthlySalary,
      currency: salaryProfile.currency,
      calendarDaysInMonth: daysInMonth,
      weekendDays: weekendCount,
      holidayDays: holidayCount,
      scheduledWorkingDays,
      configuredPayableWorkingDays,
      dailySalaryRate,
      presentDays,
      attendanceDays: breakdown.filter((day) => day.morningAttended || day.afternoonAttended).length,
      halfDays,
      paidLeaveDays,
      unpaidLeaveDays,
      missingLoginDays,
      confirmedAbsentDays,
      totalAbsenceDeductions: payable.appliedAbsenceDeductions,
      attendanceDeductionsEnabled: isDeductionEnabled,
      totalAdditions,
      totalPenalties,
      finalPayableSalary,
      isConfirmed,
      dailyBreakdown: breakdown,
    };
  }

  /**
   * Save calculation into salary_calculations table for auditing and payroll finalization
   */
  async saveSalaryCalculation(userId: string, month: number, year: number, calculatedBy?: string, notes?: string) {
    const userRes = await this.db.query('SELECT role FROM users WHERE id = $1', [userId]);
    if (!userRes.rows.length) {
      throw new NotFoundException(`User with ID ${userId} not found`);
    }
    if (userRes.rows[0].role === 'main_admin') {
      throw new BadRequestException('Super Admin cannot have salary calculations saved');
    }

    const calc = await this.calculateSalary(userId, month, year);

    await this.db.query(
      `INSERT INTO salary_calculations (
          user_id, month, year, base_salary, working_days, present_days, absent_days,
          missing_days, holidays_count, weekend_days, paid_leave_days, unpaid_leave_days,
          daily_rate, total_deductions, bonus_or_additions, final_payable, status, notes,
          calculated_by, calculated_at, updated_at
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, 'confirmed', $17, $18, clock_timestamp(), clock_timestamp())
       ON CONFLICT (user_id, month, year)
       DO UPDATE SET
          base_salary = EXCLUDED.base_salary,
          working_days = EXCLUDED.working_days,
          present_days = EXCLUDED.present_days,
          absent_days = EXCLUDED.absent_days,
          missing_days = EXCLUDED.missing_days,
          holidays_count = EXCLUDED.holidays_count,
          weekend_days = EXCLUDED.weekend_days,
          paid_leave_days = EXCLUDED.paid_leave_days,
          unpaid_leave_days = EXCLUDED.unpaid_leave_days,
          daily_rate = EXCLUDED.daily_rate,
          total_deductions = EXCLUDED.total_deductions,
          bonus_or_additions = EXCLUDED.bonus_or_additions,
          final_payable = EXCLUDED.final_payable,
          status = 'confirmed',
          notes = EXCLUDED.notes,
          calculated_by = EXCLUDED.calculated_by,
          updated_at = clock_timestamp()`,
      [
        userId,
        month,
        year,
        calc.monthlyBaseSalary,
        calc.configuredPayableWorkingDays,
        calc.presentDays + calc.halfDays * 0.5,
        calc.confirmedAbsentDays + calc.unpaidLeaveDays,
        calc.missingLoginDays,
        calc.holidayDays,
        calc.weekendDays,
        calc.paidLeaveDays,
        calc.unpaidLeaveDays,
        calc.dailySalaryRate,
        calc.totalAbsenceDeductions,
        calc.totalAdditions - calc.totalPenalties,
        calc.finalPayableSalary,
        notes || 'Confirmed and audited by admin',
        calculatedBy || null,
      ],
    );

    return { success: true, message: `Salary calculation for ${calc.userName} (${month}/${year}) confirmed successfully`, calculation: calc };
  }

  /**
   * Organizational Monthly Salary Report
   * Summarizes all employees for a given month and year
   * Super Admin is strictly excluded from employee payroll report.
   */
  async getOrgSalaryReport(month: number, year: number) {
    const usersRes = await this.db.query(
      `SELECT id, full_name, email, department, designation, role, avatar_url
       FROM users
       WHERE is_active = TRUE AND role != 'main_admin'
       ORDER BY department ASC, full_name ASC`,
    );

    const calculations: SalaryCalculationResult[] = [];
    let totalBaseSalary = 0;
    let totalDeductions = 0;
    let totalPayable = 0;

    for (const u of usersRes.rows) {
      const calc = await this.calculateSalary(u.id, month, year);
      calculations.push(calc);
      totalBaseSalary += calc.monthlyBaseSalary;
      totalDeductions += calc.totalAbsenceDeductions + calc.totalPenalties;
      totalPayable += calc.finalPayableSalary;
    }

    return {
      month,
      year,
      totalEmployees: usersRes.rows.length,
      currency: 'BDT',
      totalBaseSalary: Math.round(totalBaseSalary * 100) / 100,
      totalDeductions: Math.round(totalDeductions * 100) / 100,
      totalPayable: Math.round(totalPayable * 100) / 100,
      employees: calculations,
    };
  }
}
