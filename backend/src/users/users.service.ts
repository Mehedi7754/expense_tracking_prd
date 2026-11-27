import { Injectable, NotFoundException, ForbiddenException, ConflictException, Logger, BadRequestException } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';
import { FcmService } from '../notifications/fcm.service';
import { EmailService } from '../email/email.service';
import { resolveCanonicalDepartment } from './department.util';
import * as bcrypt from 'bcryptjs';
import type { PoolClient } from 'pg';

@Injectable()
export class UsersService {
  private readonly logger = new Logger(UsersService.name);

  constructor(
    private readonly db: DatabaseService,
    private readonly fcmService: FcmService,
    private readonly emailService: EmailService,
  ) {}

  private async syncAssignedProjects(
    client: PoolClient,
    userId: string,
    assignedProjectIds: unknown,
    actor: any,
  ) {
    if (!Array.isArray(assignedProjectIds) || !assignedProjectIds.every(
      (id) => typeof id === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id),
    )) throw new BadRequestException('Assigned projects must be a list of project IDs');

    const desired = new Set<string>(assignedProjectIds.map((id: string) => id.toLowerCase()));
    const current = await client.query('SELECT project_id FROM project_members WHERE user_id = $1', [userId]);
    const existing = new Set<string>(current.rows.map((row) => row.project_id));
    const added = [...desired].filter((id) => !existing.has(id));
    const removed = [...existing].filter((id) => !desired.has(id));
    const changed = [...added, ...removed];
    if (!changed.length) return;

    if (!actor?.id || !['main_admin', 'admin', 'project_manager'].includes(actor.role)) {
      throw new ForbiddenException('You cannot manage project assignments');
    }
    const projects = await client.query(
      `SELECT p.id, p.created_by, pm.can_manage_team
       FROM projects p
       LEFT JOIN project_members pm ON pm.project_id = p.id AND pm.user_id = $2
       WHERE p.id = ANY($1::uuid[])`,
      [changed, actor.id],
    );
    if (projects.rows.length !== changed.length) throw new BadRequestException('One or more projects were not found');
    if (!['main_admin', 'admin'].includes(actor.role) && projects.rows.some(
      (project) => project.created_by !== actor.id && !project.can_manage_team,
    )) throw new ForbiddenException('You do not have permission to manage members for this project');

    if (removed.length) {
      await client.query('DELETE FROM project_members WHERE user_id = $1 AND project_id = ANY($2::uuid[])', [userId, removed]);
    }
    for (const projectId of added) {
      await client.query(
        `INSERT INTO project_members (project_id, user_id, role_in_project)
         VALUES ($1, $2, 'Member') ON CONFLICT (project_id, user_id) DO NOTHING`,
        [projectId, userId],
      );
    }
  }

  async getDepartments() {
    const result = await this.db.query(`
      SELECT d.id, d.name, COUNT(u.id)::int AS employee_count
      FROM departments d
      LEFT JOIN users u ON LOWER(TRIM(u.department)) = LOWER(TRIM(d.name))
      GROUP BY d.id, d.name
      ORDER BY LOWER(d.name), d.name
    `);
    return result.rows.map((row) => ({
      id: row.id,
      name: row.name,
      employeeCount: Number(row.employee_count || 0),
    }));
  }

  async createDepartment(input: unknown) {
    const name = this.cleanDepartmentName(input);
    try {
      await this.db.query(
        'INSERT INTO departments (name) VALUES ($1) ON CONFLICT DO NOTHING',
        [name],
      );
      const result = await this.db.query(
        'SELECT id, name FROM departments WHERE LOWER(TRIM(name)) = LOWER($1) LIMIT 1',
        [name],
      );
      return result.rows[0];
    } catch (error: any) {
      if (error?.code === '23505') throw new ConflictException('A department with this name already exists');
      throw error;
    }
  }

  async renameDepartment(id: string, input: unknown) {
    const name = this.cleanDepartmentName(input);
    try {
      return await this.db.transaction(async (client) => {
        const currentResult = await client.query('SELECT id, name FROM departments WHERE id = $1', [id]);
        if (!currentResult.rows.length) throw new NotFoundException('Department not found');
        const currentName = currentResult.rows[0].name;
        const updatedResult = await client.query(
          'UPDATE departments SET name = $1, updated_at = NOW() WHERE id = $2 RETURNING id, name',
          [name, id],
        );
        await client.query(
          'UPDATE users SET department = $1, updated_at = NOW() WHERE LOWER(TRIM(department)) = LOWER($2)',
          [updatedResult.rows[0].name, currentName],
        );
        return updatedResult.rows[0];
      });
    } catch (error: any) {
      if (error?.code === '23505') throw new ConflictException('A department with this name already exists');
      throw error;
    }
  }

  async mergeDepartments(sourceId: string, targetId: string) {
    if (!sourceId || !targetId || sourceId === targetId) {
      throw new BadRequestException('Choose two different departments to merge');
    }
    return this.db.transaction(async (client) => {
      const result = await client.query(
        'SELECT id, name FROM departments WHERE id = ANY($1::uuid[])',
        [[sourceId, targetId]],
      );
      const source = result.rows.find((row) => row.id === sourceId);
      const target = result.rows.find((row) => row.id === targetId);
      if (!source || !target) throw new NotFoundException('Source or target department was not found');
      await client.query(
        'UPDATE users SET department = $1, updated_at = NOW() WHERE LOWER(TRIM(department)) = LOWER($2)',
        [target.name, source.name],
      );
      await client.query('DELETE FROM departments WHERE id = $1', [sourceId]);
      return target;
    });
  }

  private cleanDepartmentName(input: unknown): string {
    const name = (typeof input === 'string' ? input : '').trim().replace(/\s+/g, ' ');
    if (!name) throw new BadRequestException('Department name is required');
    if (name.length > 100) throw new BadRequestException('Department name must be 100 characters or fewer');
    return name;
  }

  async findAll(query?: string) {
    let sql = `
      SELECT u.id, u.employee_code, u.email, u.full_name, u.role, u.department, u.designation, u.phone, u.avatar_url, u.is_active, u.created_at,
             COALESCE(ARRAY_AGG(pm.project_id) FILTER (WHERE pm.project_id IS NOT NULL), '{}') AS assigned_project_ids
      FROM users u
      LEFT JOIN project_members pm ON pm.user_id = u.id
    `;
    const params: any[] = [];

    if (query && query.trim().length > 0) {
      sql += ` WHERE (u.full_name ILIKE $1 OR u.email ILIKE $1 OR u.employee_code ILIKE $1)`;
      params.push(`%${query.trim()}%`);
    }

    sql += ` GROUP BY u.id ORDER BY u.full_name ASC`;

    const res = await this.db.query(sql, params);
    return res.rows.map((r) => ({
      id: r.id,
      employeeCode: r.employee_code || '',
      name: r.full_name,
      email: r.email,
      role: r.role,
      department: r.department || '',
      designation: r.designation || '',
      phone: r.phone || '',
      avatarUrl: r.avatar_url,
      isActive: r.is_active,
      is_active: r.is_active,
      isApproved: r.is_active,
      is_approved: r.is_active,
      assignedProjectIds: r.assigned_project_ids || [],
      assigned_project_ids: r.assigned_project_ids || [],
      createdAt: r.created_at,
      created_at: r.created_at,
    }));
  }

  async findByEmail(email: string) {
    const res = await this.db.query(
      `SELECT u.id, u.employee_code, u.email, u.full_name, u.role, u.department, u.designation, u.phone, u.avatar_url, u.is_active, u.created_at,
              COALESCE(ARRAY_AGG(pm.project_id) FILTER (WHERE pm.project_id IS NOT NULL), '{}') AS assigned_project_ids
       FROM users u
       LEFT JOIN project_members pm ON pm.user_id = u.id
       WHERE u.email = $1
       GROUP BY u.id`,
      [email.trim().toLowerCase()],
    );

    if (!res.rows.length) return null;
    const r = res.rows[0];
    return {
      id: r.id,
      employeeCode: r.employee_code || '',
      name: r.full_name,
      email: r.email,
      role: r.role,
      department: r.department || '',
      designation: r.designation || '',
      phone: r.phone || '',
      avatarUrl: r.avatar_url,
      isActive: r.is_active,
      is_active: r.is_active,
      isApproved: r.is_active,
      is_approved: r.is_active,
      assignedProjectIds: r.assigned_project_ids || [],
      assigned_project_ids: r.assigned_project_ids || [],
      createdAt: r.created_at,
      created_at: r.created_at,
    };
  }

  async findOne(id: string) {
    const res = await this.db.query(
      `SELECT u.id, u.employee_code, u.email, u.full_name, u.role, u.department, u.designation, u.phone, u.avatar_url, u.is_active, u.created_at,
              COALESCE(ARRAY_AGG(pm.project_id) FILTER (WHERE pm.project_id IS NOT NULL), '{}') AS assigned_project_ids
       FROM users u
       LEFT JOIN project_members pm ON pm.user_id = u.id
       WHERE u.id = $1
       GROUP BY u.id`,
      [id],
    );
    if (!res.rows.length) return null;
    const r = res.rows[0];
    return {
      id: r.id,
      employeeCode: r.employee_code || '',
      name: r.full_name,
      email: r.email,
      role: r.role,
      department: r.department || '',
      designation: r.designation || '',
      phone: r.phone || '',
      avatarUrl: r.avatar_url,
      isActive: r.is_active,
      is_active: r.is_active,
      isApproved: r.is_active,
      is_approved: r.is_active,
      assignedProjectIds: r.assigned_project_ids || [],
      assigned_project_ids: r.assigned_project_ids || [],
      createdAt: r.created_at,
      created_at: r.created_at,
    };
  }

  async create(data: any, creator?: any) {
    const email = (data.email || '').trim().toLowerCase();
    const fullName = data.name || data.fullName || data.full_name || email.split('@')[0];
    let rawRole = (data.role || 'project_member').toString();
    const cleanRole = rawRole.toLowerCase().replace(/_/g, '');
    let role = 'project_member';
    if (cleanRole === 'mainadmin' || cleanRole === 'admin') {
      role = 'main_admin';
    } else if (cleanRole === 'projectmanager' || cleanRole === 'manager') {
      role = 'project_manager';
    } else if (cleanRole === 'finance') {
      role = 'finance';
    } else if (cleanRole === 'viewer') {
      role = 'viewer';
    } else {
      role = 'project_member';
    }
    
    // Strict Role Hierarchy: Only main_admin can create/assign main_admin
    const creatorRole = creator?.role?.replace(/_/g, '').toLowerCase();
    if (role === 'main_admin') {
      if (creatorRole !== 'mainadmin') {
        throw new ForbiddenException('Only Super Admin can assign the Admin / Super Admin role.');
      }
    }

    const department = await resolveCanonicalDepartment(this.db, data.department || 'General');
    const designation = data.designation || '';
    const employeeCode = (data.employeeCode ?? data.employee_code ?? '').toString().trim();
    if (employeeCode.length > 64) throw new ConflictException('Employee ID must be 64 characters or fewer');
    if (employeeCode) {
      const duplicate = await this.db.query(
        'SELECT id FROM users WHERE LOWER(employee_code) = LOWER($1) AND LOWER(email::text) <> $2 LIMIT 1',
        [employeeCode, email],
      );
      if (duplicate.rows.length) throw new ConflictException('Employee ID is already in use');
    }
    const phone = data.phone || '';
    const passwordHash = await bcrypt.hash(data.password || 'password123', 10);

    const res = await this.db.transaction(async (client) => {
      const created = await client.query(
        `INSERT INTO users (email, password_hash, full_name, role, department, designation, employee_code, phone, is_active)
       VALUES ($1, $2, $3, $4, $5, $6, NULLIF($7, ''), $8, TRUE)
       ON CONFLICT (email) DO UPDATE
       SET full_name = EXCLUDED.full_name,
           password_hash = EXCLUDED.password_hash,
           role = EXCLUDED.role,
           department = EXCLUDED.department,
           designation = EXCLUDED.designation,
           employee_code = EXCLUDED.employee_code,
           phone = EXCLUDED.phone,
           is_active = TRUE,
           updated_at = NOW()
       RETURNING id, employee_code, email, full_name, role, department, designation, phone, avatar_url, is_active`,
        [email, passwordHash, fullName, role, department, designation, employeeCode, phone],
      );
      if (data.assignedProjectIds !== undefined) {
        await this.syncAssignedProjects(client, created.rows[0].id, data.assignedProjectIds, creator);
      }
      return created;
    });
    return this.findOne(res.rows[0].id);
  }

  async update(id: string, data: any, updater?: any) {
    const clean = (id || '').trim();
    const userRes = await this.db.query(
      `SELECT id FROM users WHERE id::text = $1 OR email ILIKE $1 LIMIT 1`,
      [clean],
    );
    if (!userRes.rows.length) {
      throw new NotFoundException('User not found');
    }
    const targetId = userRes.rows[0].id;

    const fields: string[] = [];
    const values: any[] = [];
    let idx = 1;

    if (data.name || data.fullName || data.full_name) {
      fields.push(`full_name = $${idx++}`);
      values.push(data.name || data.fullName || data.full_name);
    }
    if (data.email !== undefined && typeof data.email === 'string' && data.email.trim().length > 0) {
      fields.push(`email = $${idx++}`);
      values.push(data.email.trim().toLowerCase());
    }
    if (data.role) {
      const rawTarget = data.role.toString();
      const cleanTarget = rawTarget.toLowerCase().replace(/_/g, '');
      let mappedRole = 'project_member';
      if (cleanTarget === 'mainadmin' || cleanTarget === 'admin') {
        mappedRole = 'main_admin';
      } else if (cleanTarget === 'projectmanager' || cleanTarget === 'manager') {
        mappedRole = 'project_manager';
      } else if (cleanTarget === 'finance') {
        mappedRole = 'finance';
      } else if (cleanTarget === 'viewer') {
        mappedRole = 'viewer';
      } else {
        mappedRole = 'project_member';
      }

      const updaterRole = updater?.role?.replace(/_/g, '').toLowerCase();
      if (mappedRole === 'main_admin') {
        if (updaterRole !== 'mainadmin') {
          throw new ForbiddenException('Only Super Admin can assign the Admin / Super Admin role.');
        }
      }
      fields.push(`role = $${idx++}`);
      values.push(mappedRole);
    }
    if (data.department !== undefined) {
      fields.push(`department = $${idx++}`);
      values.push(await resolveCanonicalDepartment(this.db, data.department || 'General'));
    }
    if (data.designation !== undefined) {
      fields.push(`designation = $${idx++}`);
      values.push(data.designation);
    }
    if (data.employeeCode !== undefined || data.employee_code !== undefined) {
      const employeeCode = (data.employeeCode ?? data.employee_code ?? '').toString().trim();
      if (employeeCode.length > 64) throw new ConflictException('Employee ID must be 64 characters or fewer');
      if (employeeCode) {
        const duplicate = await this.db.query(
          'SELECT id FROM users WHERE LOWER(employee_code) = LOWER($1) AND id <> $2 LIMIT 1',
          [employeeCode, targetId],
        );
        if (duplicate.rows.length) throw new ConflictException('Employee ID is already in use');
      }
      fields.push(`employee_code = NULLIF($${idx++}, '')`);
      values.push(employeeCode);
    }
    if (data.phone !== undefined) {
      fields.push(`phone = $${idx++}`);
      values.push(data.phone);
    }
    if (data.password && typeof data.password === 'string' && data.password.trim().length > 0) {
      const passwordHash = await bcrypt.hash(data.password.trim(), 10);
      fields.push(`password_hash = $${idx++}`);
      values.push(passwordHash);
    }
    if (data.isActive !== undefined || data.is_active !== undefined) {
      fields.push(`is_active = $${idx++}`);
      values.push(data.isActive ?? data.is_active);
    }
    if (data.avatarUrl !== undefined || data.avatar_url !== undefined) {
      fields.push(`avatar_url = $${idx++}`);
      values.push(data.avatarUrl ?? data.avatar_url);
    }

    if (!fields.length && data.assignedProjectIds === undefined) return this.findOne(targetId);

    await this.db.transaction(async (client) => {
      if (fields.length) {
        fields.push(`updated_at = NOW()`);
        values.push(targetId);
        await client.query(`UPDATE users SET ${fields.join(', ')} WHERE id = $${idx}`, values);
      }
      if (data.assignedProjectIds !== undefined) {
        await this.syncAssignedProjects(client, targetId, data.assignedProjectIds, updater);
      }
    });
    return this.findOne(targetId);
  }

  async updateRole(id: string, role: string) {
    const userRes = await this.db.query(
      `SELECT id FROM users WHERE id::text = $1 OR email ILIKE $1 LIMIT 1`,
      [id.trim()],
    );
    if (!userRes.rows.length) return null;
    const targetId = userRes.rows[0].id;
    await this.db.query(
      `UPDATE users SET role = $1, updated_at = NOW() WHERE id = $2`,
      [role, targetId],
    );
    return this.findOne(targetId);
  }

  async updateStatus(id: string, isActive: boolean) {
    const userRes = await this.db.query(
      `SELECT id, email, full_name, is_active FROM users WHERE id::text = $1 OR email ILIKE $1 LIMIT 1`,
      [id.trim()],
    );
    if (!userRes.rows.length) return null;
    const targetUser = userRes.rows[0];
    const targetId = targetUser.id;
    const wasInactive = targetUser.is_active !== true;

    await this.db.query(
      `UPDATE users SET is_active = $1, updated_at = NOW() WHERE id = $2`,
      [isActive, targetId],
    );

    // If account transitioned from inactive to active, dispatch approval email & FCM push
    if (wasInactive && isActive === true) {
      this.dispatchApprovalNotifications(targetUser);
    }

    return this.findOne(targetId);
  }

  private async dispatchApprovalNotifications(user: { id: string; email: string; full_name: string }) {
    try {
      // Resolve dedicated mobile app download portal dynamically
      const defaultDownloadPortal = process.env.APP_DOWNLOAD_PORTAL_URL || process.env.FRONTEND_URL || '/download';
      let downloadUrl = defaultDownloadPortal;
      try {
        const releaseRes = await this.db.query(
          `SELECT download_url FROM app_releases WHERE is_latest = TRUE ORDER BY created_at DESC LIMIT 1`,
        );
        if (releaseRes.rows.length && releaseRes.rows[0].download_url) {
          downloadUrl = releaseRes.rows[0].download_url;
        }
      } catch (_) {}

      // Send branded approval email with app download link
      await this.emailService.sendEmployeeAccountApproved(user.email, user.full_name, downloadUrl);

      // Send real-time FCM push notification to employee's device if registered
      await this.fcmService.sendPushToUser(
        user.id,
        'Account Approved! 🎉',
        'Your Geospatial Works account has been verified. You can now log in and use the mobile app.',
        { type: 'account_approved', userId: user.id },
      );
    } catch (err) {
      this.logger.error(`Failed to dispatch approval notification for ${user.email}`, err);
    }
  }

  async delete(id: string) {
    const clean = (id || '').trim();
    if (!clean) return { success: false, message: 'Invalid ID' };

    const userRes = await this.db.query(
      `SELECT id, email FROM users WHERE id::text = $1 OR email ILIKE $1 LIMIT 1`,
      [clean],
    );
    if (!userRes.rows.length) {
      return { success: true, message: 'User already deleted or not found' };
    }
    const targetId = userRes.rows[0].id;
    const targetEmail = userRes.rows[0].email;

    // Hard delete cascade all dependent references to guarantee clean permanent deletion
    await this.db.query(`DELETE FROM expense_comments WHERE author_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM expenses WHERE employee_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM attendance_records WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM employee_salaries WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM leave_records WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM salary_calculations WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM chat_messages WHERE sender_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`
      DELETE FROM chat_channels 
      WHERE type = 'direct' 
        AND id IN (SELECT channel_id FROM chat_participants WHERE user_id = $1)
    `, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM chat_participants WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM notifications WHERE user_id = $1 OR actor_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM user_fcm_tokens WHERE user_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`DELETE FROM password_resets WHERE email = $1`, [targetEmail]).catch(() => {});
    await this.db.query(`UPDATE tasks SET assignee_id = NULL WHERE assignee_id = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE projects SET created_by = NULL WHERE created_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE project_revenues SET created_by = NULL WHERE created_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE expenses SET justification_reviewed_by = NULL WHERE justification_reviewed_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE holidays SET created_by = NULL WHERE created_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE leave_records SET approved_by = NULL WHERE approved_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE salary_calculations SET calculated_by = NULL WHERE calculated_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE salary_adjustments SET adjusted_by = NULL WHERE adjusted_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE chat_channels SET created_by = NULL WHERE created_by = $1`, [targetId]).catch(() => {});
    await this.db.query(`UPDATE audit_logs SET user_id = NULL WHERE user_id = $1`, [targetId]).catch(() => {});

    await this.db.query(`DELETE FROM users WHERE id = $1`, [targetId]);

    return { success: true, id: targetId };
  }

  async saveFcmToken(userId: string, token: string, deviceInfo?: string) {
    return this.fcmService.saveToken(userId, token, deviceInfo);
  }
}
