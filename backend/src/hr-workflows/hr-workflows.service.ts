import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

type Actor = { id: string; role: string };
const managerRoles = new Set(['main_admin', 'admin', 'project_manager', 'finance_manager', 'finance']);
const financeRoles = new Set(['main_admin', 'finance_manager']);
const uuid = (value: unknown) => typeof value === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
const monthDate = (value: unknown) => typeof value === 'string' && /^\d{4}-(0[1-9]|1[0-2])$/.test(value) ? `${value}-01` : null;
const validDate = (value: unknown) => typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value) && !Number.isNaN(new Date(`${value}T00:00:00Z`).getTime()) && new Date(`${value}T00:00:00Z`).toISOString().slice(0, 10) === value;
const money = (value: unknown) => Number.isFinite(Number(value)) && Number(value) > 0 && Number(value) <= 1_000_000_000 ? Math.round(Number(value) * 100) / 100 : null;

@Injectable()
export class HrWorkflowsService {
  constructor(private readonly db: DatabaseService) {}

  async timesheets(actor: Actor, month?: string) {
    const period = month ? monthDate(month) : null;
    if (month && !period) throw new BadRequestException('Month must be YYYY-MM');
    const result = await this.db.query(`SELECT t.id, t.user_id AS "userId", u.full_name AS "userName", u.employee_code AS "employeeCode", u.department,
      t.project_id AS "projectId", p.name AS "projectName", t.work_date::text AS "workDate", t.hours::float AS hours,
      t.work_summary AS "workSummary", t.status, t.review_note AS "reviewNote", t.created_at AS "createdAt",
      (SELECT COUNT(*)::int FROM attendance_records ar WHERE ar.user_id=t.user_id AND ar.date=t.work_date) AS "attendanceSessions"
      FROM hr_timesheets t JOIN users u ON u.id=t.user_id LEFT JOIN projects p ON p.id=t.project_id
      WHERE ($1::uuid IS NULL OR t.user_id=$1) AND ($2::date IS NULL OR (t.work_date >= $2 AND t.work_date < $2::date + INTERVAL '1 month'))
      ORDER BY t.work_date DESC, t.created_at DESC LIMIT 1000`, [managerRoles.has(actor.role) ? null : actor.id, period]);
    return result.rows;
  }

  async createTimesheet(actor: Actor, data: Record<string, unknown>) {
    const userId = managerRoles.has(actor.role) && uuid(data.userId) ? String(data.userId) : actor.id;
    if (!validDate(data.workDate)) throw new BadRequestException('Enter a valid work date');
    if (String(data.workDate) > new Date().toISOString().slice(0, 10)) throw new BadRequestException('Work date cannot be in the future');
    const hours = Number(data.hours);
    if (!Number.isFinite(hours) || hours <= 0 || hours > 24) throw new BadRequestException('Hours must be above zero and at most 24');
    const summary = String(data.workSummary || '').trim();
    if (summary.length < 3 || summary.length > 2000) throw new BadRequestException('Work summary must be 3–2000 characters');
    const projectId = data.projectId || null;
    if (projectId && !uuid(projectId)) throw new BadRequestException('Invalid project');
    if (projectId && !managerRoles.has(actor.role)) {
      const membership = await this.db.query('SELECT 1 FROM project_members WHERE project_id=$1 AND user_id=$2', [projectId, userId]);
      if (!membership.rowCount) throw new ForbiddenException('You are not assigned to this project');
    }
    return this.db.transaction(async (client) => {
      await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', [`${userId}:${data.workDate}`]);
      const person = await client.query('SELECT 1 FROM users WHERE id=$1', [userId]);
      if (!person.rowCount) throw new BadRequestException('Employee not found');
      if (projectId) {
        const project = await client.query('SELECT 1 FROM projects WHERE id=$1', [projectId]);
        if (!project.rowCount) throw new BadRequestException('Project not found');
      }
      const total = await client.query('SELECT COALESCE(SUM(hours),0)::float AS hours FROM hr_timesheets WHERE user_id=$1 AND work_date=$2', [userId, data.workDate]);
      if (Number(total.rows[0].hours) + hours > 24) throw new BadRequestException('Total recorded hours for this day cannot exceed 24');
      const result = await client.query(`INSERT INTO hr_timesheets (user_id,project_id,work_date,hours,work_summary)
        VALUES ($1,$2,$3,$4,$5) RETURNING id`, [userId, projectId, data.workDate, hours, summary]);
      return { id: result.rows[0].id };
    });
  }

  async reviewTimesheet(actor: Actor, id: string, data: Record<string, unknown>) {
    if (!managerRoles.has(actor.role)) throw new ForbiddenException('Manager access required');
    if (!uuid(id) || !['approved', 'rejected'].includes(String(data.status))) throw new BadRequestException('Invalid timesheet decision');
    const note = String(data.note || '').trim().slice(0, 2000);
    const result = await this.db.query(`UPDATE hr_timesheets SET status=$1,reviewed_by=$2,reviewed_at=NOW(),review_note=$3,updated_at=NOW()
      WHERE id=$4 AND status='submitted' AND user_id<>$2 RETURNING id`, [data.status, actor.id, note || null, id]);
    if (!result.rowCount) throw new BadRequestException('Timesheet is unavailable, already reviewed, or belongs to you');
    return result.rows[0];
  }

  async allocations(actor: Actor, month?: string) {
    const period = month ? monthDate(month) : null;
    if (month && !period) throw new BadRequestException('Month must be YYYY-MM');
    const result = await this.db.query(`SELECT a.id,a.project_id AS "projectId",p.name AS "projectName",a.user_id AS "userId",u.full_name AS "userName",
      u.employee_code AS "employeeCode",u.department,a.payroll_month::text AS "payrollMonth",a.amount::float AS amount,a.notes,
      a.created_at AS "createdAt" FROM project_salary_allocations a JOIN projects p ON p.id=a.project_id JOIN users u ON u.id=a.user_id
      WHERE ($1::uuid IS NULL OR a.user_id=$1) AND ($2::date IS NULL OR a.payroll_month=$2)
      ORDER BY a.payroll_month DESC,p.name,u.full_name LIMIT 1000`, [financeRoles.has(actor.role) ? null : actor.id, period]);
    return result.rows;
  }

  async saveAllocation(actor: Actor, data: Record<string, unknown>) {
    if (!financeRoles.has(actor.role)) throw new ForbiddenException('Finance access required');
    if (!uuid(data.projectId) || !uuid(data.userId)) throw new BadRequestException('Select a project and employee');
    const period = monthDate(data.month);
    const amount = money(data.amount);
    if (!period || amount === null) throw new BadRequestException('Enter a valid month and positive amount');
    const notes = String(data.notes || '').trim().slice(0, 2000);
    return this.db.transaction(async (client) => {
      const assigned = await client.query('SELECT 1 FROM project_members WHERE project_id=$1 AND user_id=$2', [data.projectId, data.userId]);
      if (!assigned.rowCount) throw new BadRequestException('Employee must be assigned to this project');
      const salary = await client.query('SELECT monthly_salary FROM employee_salaries WHERE user_id=$1', [data.userId]);
      if (!salary.rowCount) throw new BadRequestException('Set the employee salary before allocating it');
      const other = await client.query(`SELECT COALESCE(SUM(amount),0)::float AS amount FROM project_salary_allocations
        WHERE user_id=$1 AND payroll_month=$2 AND project_id<>$3`, [data.userId, period, data.projectId]);
      if (Number(other.rows[0].amount) + amount > Number(salary.rows[0].monthly_salary)) throw new BadRequestException('Project allocations exceed the employee monthly salary');
      const result = await client.query(`INSERT INTO project_salary_allocations (project_id,user_id,payroll_month,amount,notes,created_by)
        VALUES ($1,$2,$3,$4,$5,$6) ON CONFLICT (project_id,user_id,payroll_month)
        DO UPDATE SET amount=EXCLUDED.amount,notes=EXCLUDED.notes,updated_at=NOW() RETURNING id`,
        [data.projectId, data.userId, period, amount, notes || null, actor.id]);
      return { id: result.rows[0].id };
    });
  }

  async advances(actor: Actor) {
    const result = await this.db.query(`SELECT
      a.id,
      a.user_id AS "userId",
      u.full_name AS "userName",
      u.employee_code AS "employeeCode",
      u.department,
      a.project_id AS "projectId",
      p.name AS "projectName",
      p.project_code AS "projectCode",
      a.amount::float AS amount,
      a.outstanding_amount::float AS "outstandingAmount",
      a.purpose,
      a.status,
      a.due_date::text AS "dueDate",
      a.settlement_action AS "settlementAction",
      a.settlement_reference AS "settlementReference",
      COALESCE(a.documents, '[]'::jsonb) AS documents,
      COALESCE(a.expense_items, '[]'::jsonb) AS "expenseItems",
      a.requested_at AS "requestedAt",
      a.reviewed_at AS "reviewedAt",
      rev.full_name AS "reviewerName",
      a.review_note AS "reviewNote",
      a.settled_at AS "settledAt",
      COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', s.id,
          'amount', s.amount::float,
          'note', s.note,
          'recordedAt', s.recorded_at,
          'recordedByName', ru.full_name
        ) ORDER BY s.recorded_at DESC)
        FROM employee_advance_settlements s
        LEFT JOIN users ru ON ru.id = s.recorded_by
        WHERE s.advance_id = a.id
      ), '[]'::jsonb) AS settlements
      FROM employee_advances a
      JOIN users u ON u.id = a.user_id
      LEFT JOIN projects p ON p.id = a.project_id
      LEFT JOIN users rev ON rev.id = a.reviewed_by
      WHERE ($1::uuid IS NULL OR a.user_id = $1)
      ORDER BY a.requested_at DESC LIMIT 1000`, [financeRoles.has(actor.role) ? null : actor.id]);
    return result.rows;
  }

  async requestAdvance(actor: Actor, data: Record<string, unknown>) {
    const userId = financeRoles.has(actor.role) && uuid(data.userId) ? String(data.userId) : actor.id;
    const amount = money(data.amount);
    const purpose = String(data.purpose || '').trim();
    const projectId = uuid(data.projectId) ? String(data.projectId) : null;
    const dueDate = validDate(data.dueDate) ? String(data.dueDate) : null;
    const documents = Array.isArray(data.documents) ? data.documents : [];
    if (amount === null || purpose.length < 3 || purpose.length > 2000) throw new BadRequestException('Enter a positive amount and a purpose of 3–2000 characters');
    const result = await this.db.query(
      `INSERT INTO employee_advances (user_id, project_id, due_date, amount, purpose, documents) VALUES ($1,$2,$3,$4,$5,$6::jsonb) RETURNING id`,
      [userId, projectId, dueDate, amount, purpose, JSON.stringify(documents)],
    );
    return { id: result.rows[0].id };
  }

  async updateAdvance(actor: Actor, id: string, data: Record<string, unknown>) {
    if (!uuid(id)) throw new BadRequestException('Invalid advance');
    const isFinance = financeRoles.has(actor.role);
    const existingRes = await this.db.query('SELECT * FROM employee_advances WHERE id=$1', [id]);
    if (!existingRes.rowCount) throw new NotFoundException('Advance not found');
    const existing = existingRes.rows[0];
    if (!isFinance && existing.user_id !== actor.id) throw new ForbiddenException('Access denied');

    const projectId = data.projectId === null ? null : uuid(data.projectId) ? String(data.projectId) : existing.project_id;
    const dueDate = data.dueDate === null ? null : validDate(data.dueDate) ? String(data.dueDate) : existing.due_date;
    const purpose = typeof data.purpose === 'string' && data.purpose.trim().length >= 3 ? data.purpose.trim().slice(0, 2000) : existing.purpose;
    const allowedActions = ['return_remaining', 'carry_forward', 'adjust_expense', 'keep_outstanding'];
    const settlementAction = isFinance && typeof data.settlementAction === 'string' && allowedActions.includes(data.settlementAction)
      ? data.settlementAction
      : existing.settlement_action;
    const settlementReference = isFinance && typeof data.settlementReference === 'string'
      ? data.settlementReference.trim().slice(0, 200) || null
      : existing.settlement_reference;
    const reviewNote = isFinance && typeof data.reviewNote === 'string'
      ? data.reviewNote.trim().slice(0, 2000) || null
      : existing.review_note;
    const documents = Array.isArray(data.documents) ? data.documents : existing.documents || [];
    const expenseItems = Array.isArray(data.expenseItems) ? data.expenseItems : existing.expense_items || [];

    const result = await this.db.query(
      `UPDATE employee_advances
       SET project_id=$1, due_date=$2, purpose=$3, settlement_action=$4, settlement_reference=$5,
           review_note=$6, documents=$7::jsonb, expense_items=$8::jsonb
       WHERE id=$9 RETURNING id`,
      [projectId, dueDate, purpose, settlementAction, settlementReference, reviewNote, JSON.stringify(documents), JSON.stringify(expenseItems), id],
    );
    return { id: result.rows[0].id };
  }

  async decideAdvance(actor: Actor, id: string, data: Record<string, unknown>) {
    if (!financeRoles.has(actor.role)) throw new ForbiddenException('Finance access required');
    if (!uuid(id) || !['approved', 'rejected'].includes(String(data.status))) throw new BadRequestException('Invalid advance decision');
    const result = await this.db.query(`UPDATE employee_advances SET status=$1,outstanding_amount=CASE WHEN $1='approved' THEN amount ELSE 0 END,
      reviewed_by=$2,reviewed_at=NOW(),review_note=$3 WHERE id=$4 AND status='pending' AND user_id<>$2 RETURNING id`,
      [data.status, actor.id, String(data.note || '').trim().slice(0, 2000) || null, id]);
    if (!result.rowCount) throw new BadRequestException('Advance is unavailable, already reviewed, or belongs to you');
    return result.rows[0];
  }

  async settleAdvance(actor: Actor, id: string, data: Record<string, unknown>) {
    if (!financeRoles.has(actor.role)) throw new ForbiddenException('Finance access required');
    if (!uuid(id)) throw new BadRequestException('Invalid advance');
    const amount = money(data.amount);
    if (amount === null) throw new BadRequestException('Enter a positive settlement amount');
    return this.db.transaction(async (client) => {
      const existing = await client.query('SELECT outstanding_amount FROM employee_advances WHERE id=$1 AND status=$2 FOR UPDATE', [id, 'approved']);
      if (!existing.rowCount) throw new NotFoundException('Open advance not found');
      const remaining = Math.round((Number(existing.rows[0].outstanding_amount) - amount) * 100) / 100;
      if (remaining < 0) throw new BadRequestException('Settlement exceeds outstanding balance');
      await client.query(`INSERT INTO employee_advance_settlements (advance_id,amount,note,recorded_by) VALUES ($1,$2,$3,$4)`,
        [id, amount, String(data.note || '').trim().slice(0, 2000) || null, actor.id]);
      const allowedActions = ['return_remaining', 'carry_forward', 'adjust_expense', 'keep_outstanding'];
      const settlementAction = typeof data.settlementAction === 'string' && allowedActions.includes(data.settlementAction)
        ? data.settlementAction
        : null;
      const settlementReference = typeof data.settlementReference === 'string'
        ? data.settlementReference.trim().slice(0, 200) || null
        : null;
      await client.query(
        `UPDATE employee_advances
         SET outstanding_amount=$1,
             status=CASE WHEN $1=0 THEN 'settled' ELSE 'approved' END,
             settled_at=CASE WHEN $1=0 THEN NOW() ELSE NULL END,
             settlement_action=COALESCE($3, settlement_action),
             settlement_reference=COALESCE($4, settlement_reference)
         WHERE id=$2`,
        [remaining, id, settlementAction, settlementReference],
      );
      return { id, outstandingAmount: remaining };
    });
  }
}
