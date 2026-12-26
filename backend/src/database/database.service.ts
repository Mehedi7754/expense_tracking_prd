import { Injectable, OnModuleInit, OnModuleDestroy, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Pool, PoolClient, QueryResult, QueryResultRow } from 'pg';

@Injectable()
export class DatabaseService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(DatabaseService.name);
  private pool: Pool;

  constructor(private readonly config: ConfigService) {
    this.pool = new Pool({
      host: this.config.get<string>('DB_HOST', 'localhost'),
      port: Number(this.config.get<number>('DB_PORT', 5433)),
      database: this.config.get<string>('DB_NAME', 'spendwise_db'),
      user: this.config.get<string>('DB_USER', 'spendwise'),
      password: this.config.get<string>('DB_PASSWORD', 'spendwise123'),
      max: Number(this.config.get<number>('DB_POOL_MAX', 10)),
      idleTimeoutMillis: Number(this.config.get<number>('DB_IDLE_TIMEOUT', 30000)),
      connectionTimeoutMillis: Number(this.config.get<number>('DB_CONN_TIMEOUT', 2000)),
    });

    this.pool.on('error', (err) => {
      this.logger.error('Unexpected error on idle PostgreSQL client', err.stack);
    });
  }

  async onModuleInit() {
    try {
      const res = await this.pool.query('SELECT NOW() AS current_time');
      this.logger.log(`Database connected successfully: ${res.rows[0].current_time}`);
      // Auto-migrate missing columns for image uploads
      await this.pool.query('ALTER TABLE projects ADD COLUMN IF NOT EXISTS image_url TEXT;');
      await this.pool.query('ALTER TABLE projects ADD COLUMN IF NOT EXISTS site_latitude NUMERIC(10, 7);');
      await this.pool.query('ALTER TABLE projects ADD COLUMN IF NOT EXISTS site_longitude NUMERIC(10, 7);');
      await this.pool.query('ALTER TABLE projects ADD COLUMN IF NOT EXISTS site_radius_meters NUMERIC(10, 2);');
      await this.pool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_url TEXT;');
      await this.pool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS employee_code VARCHAR(64);');
      await this.pool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS home_latitude NUMERIC(10, 7);');
      await this.pool.query('ALTER TABLE users ADD COLUMN IF NOT EXISTS home_longitude NUMERIC(10, 7);');
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS hr_timesheets (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          project_id UUID REFERENCES projects(id) ON DELETE SET NULL,
          work_date DATE NOT NULL,
          hours NUMERIC(5,2) NOT NULL CHECK (hours > 0 AND hours <= 24),
          work_summary TEXT NOT NULL,
          status VARCHAR(16) NOT NULL DEFAULT 'submitted' CHECK (status IN ('submitted', 'approved', 'rejected')),
          reviewed_by UUID REFERENCES users(id),
          reviewed_at TIMESTAMPTZ,
          review_note TEXT,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
        CREATE INDEX IF NOT EXISTS idx_hr_timesheets_user_date ON hr_timesheets (user_id, work_date DESC);
        CREATE TABLE IF NOT EXISTS project_salary_allocations (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
          user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          payroll_month DATE NOT NULL,
          amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
          notes TEXT,
          created_by UUID REFERENCES users(id),
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          UNIQUE (project_id, user_id, payroll_month)
        );
        CREATE INDEX IF NOT EXISTS idx_salary_allocations_month ON project_salary_allocations (payroll_month, project_id);
        CREATE TABLE IF NOT EXISTS employee_advances (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
          purpose TEXT NOT NULL,
          status VARCHAR(16) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'settled')),
          outstanding_amount NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (outstanding_amount >= 0),
          requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          reviewed_by UUID REFERENCES users(id),
          reviewed_at TIMESTAMPTZ,
          review_note TEXT,
          settled_at TIMESTAMPTZ
        );
        CREATE INDEX IF NOT EXISTS idx_employee_advances_user ON employee_advances (user_id, requested_at DESC);
        CREATE TABLE IF NOT EXISTS employee_advance_settlements (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          advance_id UUID NOT NULL REFERENCES employee_advances(id) ON DELETE CASCADE,
          amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
          note TEXT,
          recorded_by UUID NOT NULL REFERENCES users(id),
          recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
      `);
      await this.pool.query("CREATE UNIQUE INDEX IF NOT EXISTS idx_users_employee_code_unique ON users (LOWER(employee_code)) WHERE employee_code IS NOT NULL AND employee_code <> '';");
      await this.pool.query('ALTER TABLE users ALTER COLUMN department DROP NOT NULL;').catch(() => {});
      await this.pool.query('ALTER TABLE users ALTER COLUMN designation DROP NOT NULL;').catch(() => {});
      await this.pool.query('ALTER TABLE users ALTER COLUMN phone DROP NOT NULL;').catch(() => {});

      // Keep one canonical department name per case-insensitive value and migrate legacy free-text values.
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS departments (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          name VARCHAR(100) NOT NULL,
          created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
          updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE UNIQUE INDEX IF NOT EXISTS idx_departments_name_ci ON departments (LOWER(TRIM(name)));
        WITH department_counts AS (
          SELECT TRIM(department) AS name, COUNT(*) AS user_count
          FROM users
          WHERE department IS NOT NULL AND TRIM(department) <> ''
          GROUP BY TRIM(department)
        ), ranked AS (
          SELECT name, ROW_NUMBER() OVER (
            PARTITION BY LOWER(name) ORDER BY user_count DESC, name ASC
          ) AS choice
          FROM department_counts
        )
        INSERT INTO departments (name)
        SELECT name FROM ranked WHERE choice = 1
        ON CONFLICT DO NOTHING;
        UPDATE users u
        SET department = d.name
        FROM departments d
        WHERE u.department IS NOT NULL
          AND LOWER(TRIM(u.department)) = LOWER(TRIM(d.name))
          AND u.department <> d.name;
      `);
      // Merge the two obvious misspellings visible in the existing directory screenshot.
      for (const [misspelling, canonicalName] of [['Engineerig', 'Engineering'], ['Eingineering', 'Engineering'], ['Survy', 'Survey']]) {
        const matchingDepartment = await this.pool.query(
          `SELECT source.id AS source_id, source.name AS source_name, target.name AS target_name
           FROM departments source
           JOIN departments target ON LOWER(TRIM(target.name)) = LOWER($2)
           WHERE LOWER(TRIM(source.name)) = LOWER($1) AND source.id <> target.id
           LIMIT 1`,
          [misspelling, canonicalName],
        );
        if (matchingDepartment.rows.length) {
          const match = matchingDepartment.rows[0];
          await this.pool.query(
            'UPDATE users SET department = $1, updated_at = NOW() WHERE LOWER(TRIM(department)) = LOWER($2)',
            [match.target_name, match.source_name],
          );
          await this.pool.query('DELETE FROM departments WHERE id = $1', [match.source_id]);
        }
      }

      // Auto-migrate project_members custom roles and granular permissions
      await this.pool.query(`
        ALTER TABLE project_members ALTER COLUMN role_in_project TYPE VARCHAR(100);
        ALTER TABLE project_members ALTER COLUMN role_in_project SET DEFAULT 'Member';
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_view_budget BOOLEAN NOT NULL DEFAULT TRUE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_record_revenue BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_view_expenses BOOLEAN NOT NULL DEFAULT TRUE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_create_expenses BOOLEAN NOT NULL DEFAULT TRUE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_approve_expenses BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_manage_tasks BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_update_progress BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_manage_team BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_edit_project BOOLEAN NOT NULL DEFAULT FALSE;
        ALTER TABLE project_members ADD COLUMN IF NOT EXISTS can_view_attendance BOOLEAN NOT NULL DEFAULT TRUE;
      `).catch((e) => this.logger.warn(`Project members migration note: ${e.message}`));

      // Persistent file storage for uploads
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS app_uploaded_files (
            id VARCHAR(255) PRIMARY KEY,
            category VARCHAR(50) NOT NULL,
            filename VARCHAR(255) NOT NULL UNIQUE,
            mime_type VARCHAR(100) NOT NULL,
            file_size BIGINT DEFAULT 0,
            data_base64 TEXT NOT NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ DEFAULT NOW()
        );
        ALTER TABLE app_uploaded_files ADD COLUMN IF NOT EXISTS file_size BIGINT DEFAULT 0;
        ALTER TABLE app_uploaded_files ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();
        CREATE INDEX IF NOT EXISTS idx_uploaded_files_filename ON app_uploaded_files(filename);
      `);

      // Auto-migrate Password Reset OTPs Table
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS password_resets (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            email CITEXT NOT NULL,
            otp VARCHAR(10) NOT NULL,
            expires_at TIMESTAMPTZ NOT NULL,
            is_used BOOLEAN NOT NULL DEFAULT FALSE,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_password_resets_email_otp ON password_resets(email, otp, expires_at);
      `);

      // Auto-migrate Attendance & Geo-Location Tracking Tables
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS attendance_records (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            date DATE NOT NULL DEFAULT CURRENT_DATE,
            session_type VARCHAR(20) NOT NULL DEFAULT 'morning',
            login_time TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            latitude NUMERIC(10, 7),
            longitude NUMERIC(10, 7),
            address_text TEXT DEFAULT '',
            device_info TEXT DEFAULT '',
            work_mode VARCHAR(20) NOT NULL DEFAULT 'office',
            status VARCHAR(20) NOT NULL DEFAULT 'present',
            notes TEXT DEFAULT '',
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            CONSTRAINT uq_user_date_session UNIQUE (user_id, date, session_type)
        );
        CREATE INDEX IF NOT EXISTS idx_attendance_user_date ON attendance_records(user_id, date DESC);
        CREATE INDEX IF NOT EXISTS idx_attendance_date ON attendance_records(date DESC);

        CREATE TABLE IF NOT EXISTS employee_salaries (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE UNIQUE,
            monthly_salary NUMERIC(15, 2) NOT NULL DEFAULT 50000.00,
            currency VARCHAR(3) NOT NULL DEFAULT 'BDT',
            standard_working_days INT NOT NULL DEFAULT 22,
            effective_from DATE NOT NULL DEFAULT CURRENT_DATE,
            effective_to DATE,
            created_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_employee_salaries_user_id ON employee_salaries(user_id);

        CREATE TABLE IF NOT EXISTS holidays (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            date DATE NOT NULL UNIQUE,
            name VARCHAR(150) NOT NULL,
            is_recurring BOOLEAN NOT NULL DEFAULT FALSE,
            created_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_holidays_date ON holidays(date);

        CREATE TABLE IF NOT EXISTS leave_records (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            start_date DATE NOT NULL,
            end_date DATE NOT NULL,
            leave_type VARCHAR(50) NOT NULL DEFAULT 'paid',
            reason TEXT NOT NULL DEFAULT '',
            is_approved BOOLEAN NOT NULL DEFAULT TRUE,
            approved_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_leave_records_user_dates ON leave_records(user_id, start_date, end_date);

        CREATE TABLE IF NOT EXISTS leave_allowances (
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            year INT NOT NULL CHECK (year BETWEEN 2000 AND 2100),
            leave_type VARCHAR(50) NOT NULL,
            allowed_days INT NOT NULL CHECK (allowed_days >= 0 AND allowed_days <= 366),
            updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            PRIMARY KEY (user_id, year, leave_type)
        );

        CREATE TABLE IF NOT EXISTS salary_calculations (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            month INT NOT NULL,
            year INT NOT NULL,
            base_salary NUMERIC(15, 2) NOT NULL,
            working_days INT NOT NULL,
            present_days NUMERIC(5, 1) NOT NULL DEFAULT 0.0,
            absent_days NUMERIC(5, 1) NOT NULL DEFAULT 0.0,
            missing_days NUMERIC(5, 1) NOT NULL DEFAULT 0.0,
            holidays_count INT NOT NULL DEFAULT 0,
            weekend_days INT NOT NULL DEFAULT 0,
            paid_leave_days NUMERIC(5, 1) NOT NULL DEFAULT 0.0,
            unpaid_leave_days NUMERIC(5, 1) NOT NULL DEFAULT 0.0,
            daily_rate NUMERIC(15, 2) NOT NULL,
            total_deductions NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
            bonus_or_additions NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
            final_payable NUMERIC(15, 2) NOT NULL,
            status VARCHAR(20) NOT NULL DEFAULT 'calculated',
            notes TEXT DEFAULT '',
            calculated_by UUID REFERENCES users(id) ON DELETE SET NULL,
            calculated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            CONSTRAINT uq_user_month_year UNIQUE (user_id, month, year)
        );
        CREATE INDEX IF NOT EXISTS idx_salary_calc_user_period ON salary_calculations(user_id, year, month);
        CREATE INDEX IF NOT EXISTS idx_salary_calc_period ON salary_calculations(year, month);

        CREATE TABLE IF NOT EXISTS salary_adjustments (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            salary_calculation_id UUID REFERENCES salary_calculations(id) ON DELETE CASCADE,
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            adjustment_type VARCHAR(20) NOT NULL,
            amount NUMERIC(15, 2) NOT NULL,
            reason TEXT NOT NULL,
            adjusted_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_salary_adj_calc_id ON salary_adjustments(salary_calculation_id);

        -- Clean up any lingering salary data for main_admin (Super Admin has no salary records)
        DELETE FROM employee_salaries WHERE user_id IN (SELECT id FROM users WHERE role = 'main_admin');
        DELETE FROM salary_calculations WHERE user_id IN (SELECT id FROM users WHERE role = 'main_admin');

        ALTER TABLE notifications 
        ADD COLUMN IF NOT EXISTS actor_id UUID REFERENCES users(id) ON DELETE SET NULL,
        ADD COLUMN IF NOT EXISTS actor_name VARCHAR(255),
        ADD COLUMN IF NOT EXISTS actor_avatar_url TEXT,
        ADD COLUMN IF NOT EXISTS expense_date VARCHAR(100),
        ADD COLUMN IF NOT EXISTS submitted_date VARCHAR(100),
        ADD COLUMN IF NOT EXISTS related_leave_id UUID REFERENCES leave_records(id) ON DELETE CASCADE;

        DO $$
        BEGIN
            ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'attendance_early';
        EXCEPTION
            WHEN duplicate_object THEN null;
            WHEN others THEN null;
        END $$;

        -- Auto-migrate Chat & Messenger Tables
        CREATE TABLE IF NOT EXISTS chat_channels (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            type VARCHAR(20) NOT NULL DEFAULT 'direct',
            name VARCHAR(255),
            project_id UUID REFERENCES projects(id) ON DELETE CASCADE,
            created_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_chat_channels_project ON chat_channels(project_id);
        CREATE INDEX IF NOT EXISTS idx_chat_channels_updated_at ON chat_channels(updated_at DESC);

        CREATE TABLE IF NOT EXISTS chat_participants (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            channel_id UUID NOT NULL REFERENCES chat_channels(id) ON DELETE CASCADE,
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            last_read_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            CONSTRAINT uq_channel_user UNIQUE(channel_id, user_id)
        );
        CREATE INDEX IF NOT EXISTS idx_chat_participants_user ON chat_participants(user_id);
        CREATE INDEX IF NOT EXISTS idx_chat_participants_channel ON chat_participants(channel_id);

        CREATE TABLE IF NOT EXISTS chat_messages (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            channel_id UUID NOT NULL REFERENCES chat_channels(id) ON DELETE CASCADE,
            sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            content TEXT NOT NULL DEFAULT '',
            image_url TEXT,
            file_url TEXT,
            file_name TEXT,
            file_mime_type TEXT,
            project_id UUID REFERENCES projects(id) ON DELETE SET NULL,
            reply_to_id UUID REFERENCES chat_messages(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS file_url TEXT;
        ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS file_name TEXT;
        ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS file_mime_type TEXT;
        CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_created ON chat_messages(channel_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_chat_messages_project ON chat_messages(project_id);

        -- Preserve expense records when a project is removed and support office expenses.
        ALTER TABLE expenses ALTER COLUMN project_id DROP NOT NULL;
        ALTER TABLE expenses ADD COLUMN IF NOT EXISTS expense_type VARCHAR(20) NOT NULL DEFAULT 'project';
        UPDATE expenses SET expense_type = 'office' WHERE project_id IS NULL AND expense_type <> 'office';
        DO $$
        BEGIN
            ALTER TABLE expenses DROP CONSTRAINT IF EXISTS expenses_project_id_fkey;
            ALTER TABLE expenses ADD CONSTRAINT expenses_project_id_fkey FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE SET NULL;
        EXCEPTION
            WHEN others THEN null;
        END $$;
      `);

      // Task status, priority, and assignment notifications are persisted across both clients.
      // Run enum changes as standalone statements so PostgreSQL commits new enum labels
      // before any request attempts to write them. Do not swallow failures here: the API
      // must not accept task writes until its schema is ready.
      await this.pool.query("ALTER TYPE task_status_enum ADD VALUE IF NOT EXISTS 'todo';");
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'task_assigned';");
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'task_status_updated';");
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'leave_request';");
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'leave_decision';");
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'leave_comment';");
      await this.pool.query(`
        ALTER TABLE tasks ADD COLUMN IF NOT EXISTS priority VARCHAR(20) NOT NULL DEFAULT 'medium';
        CREATE TABLE IF NOT EXISTS task_assignees (
          task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
          user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          assigned_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
          PRIMARY KEY (task_id, user_id)
        );
        CREATE INDEX IF NOT EXISTS idx_task_assignees_user ON task_assignees(user_id);
        INSERT INTO task_assignees (task_id, user_id)
        SELECT id, assignee_id FROM tasks WHERE assignee_id IS NOT NULL
        ON CONFLICT (task_id, user_id) DO NOTHING;
        ALTER TABLE notifications ADD COLUMN IF NOT EXISTS related_task_id UUID REFERENCES tasks(id) ON DELETE CASCADE;
        ALTER TABLE leave_records ADD COLUMN IF NOT EXISTS status VARCHAR(20) NOT NULL DEFAULT 'pending';
        UPDATE leave_records SET status = CASE WHEN is_approved THEN 'approved' ELSE 'pending' END WHERE status = 'pending';
        CREATE TABLE IF NOT EXISTS leave_comments (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          leave_id UUID NOT NULL REFERENCES leave_records(id) ON DELETE CASCADE,
          author_id UUID REFERENCES users(id) ON DELETE SET NULL,
          author_name VARCHAR(255) NOT NULL,
          author_role VARCHAR(100) NOT NULL DEFAULT 'project_member',
          comment_text TEXT NOT NULL,
          created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_leave_comments_leave_created ON leave_comments(leave_id, created_at);
      `);
      await this.pool.query("ALTER TABLE attendance_records ADD COLUMN IF NOT EXISTS work_mode VARCHAR(20) NOT NULL DEFAULT 'office';");
      await this.pool.query(`UPDATE attendance_records SET work_mode = CASE
        WHEN notes ILIKE '%[Work Mode: Field]%' OR notes ILIKE '%[Field Duty]%' THEN 'field'
        WHEN notes ILIKE '%[Work Mode: Home Office]%' OR notes ILIKE '%[Home Office]%' THEN 'home_office'
        WHEN notes ILIKE '%[Work Mode: Home]%' OR notes ILIKE '%[Work From Home]%' THEN 'home'
        ELSE 'office' END WHERE work_mode = 'office'`);

      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS employee_work_locations (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            date DATE NOT NULL,
            work_location VARCHAR(30) NOT NULL DEFAULT 'office',
            project_id UUID REFERENCES projects(id) ON DELETE SET NULL,
            notes TEXT,
            assigned_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
            CONSTRAINT uq_user_date_work_location UNIQUE (user_id, date)
        );
        CREATE INDEX IF NOT EXISTS idx_emp_work_loc_user ON employee_work_locations(user_id);
        CREATE INDEX IF NOT EXISTS idx_emp_work_loc_date ON employee_work_locations(date);
      `);

      // Ensure notifications table supports broadcast/admin notifications (nullable user_id) and employee_registration type
      try {
        await this.pool.query("ALTER TABLE notifications ALTER COLUMN user_id DROP NOT NULL;");
      } catch (e: any) {
        this.logger.warn(`Could not alter notifications.user_id nullability: ${e.message}`);
      }

      try {
        await this.pool.query("ALTER TABLE notifications ALTER COLUMN type TYPE VARCHAR(100) USING type::text;");
      } catch (e: any) {
        this.logger.warn(`Could not alter notifications.type to varchar: ${e.message}`);
      }

      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'employee_registration';").catch(() => {});
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'user_registration';").catch(() => {});
      await this.pool.query("ALTER TYPE notification_type_enum ADD VALUE IF NOT EXISTS 'account_approved';").catch(() => {});
      await this.pool.query("ALTER TYPE user_role_type ADD VALUE IF NOT EXISTS 'admin';").catch(() => {});

      // Backfill any existing pending employee registrations into the notifications table so admins see them in the notification dropdown
      try {
        await this.pool.query(`
          INSERT INTO notifications (user_id, title, message, full_explanation, type, actor_id, actor_name, created_at)
          SELECT NULL, 
                 'New Employee Registration', 
                 u.full_name || ' (' || u.email || ') registered and is awaiting administrator approval.',
                 'Employee ' || u.full_name || ' has submitted a registration request for Department: ' || COALESCE(u.department, 'General') || '. An administrator must review and approve their profile before they can access the mobile app and dashboard.',
                 'employee_registration',
                 u.id,
                 u.full_name,
                 COALESCE(u.created_at, NOW())
          FROM users u
          WHERE u.is_active = FALSE
            AND NOT EXISTS (
              SELECT 1 FROM notifications n 
              WHERE n.actor_id = u.id AND (n.type = 'employee_registration' OR n.type = 'user_registration')
            );
        `);
      } catch (e: any) {
        this.logger.warn(`Failed to backfill pending employee notifications: ${e.message}`);
      }

      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS app_releases (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            version_name VARCHAR(50) NOT NULL,
            build_number INT NOT NULL,
            release_notes TEXT DEFAULT '',
            file_path TEXT,
            download_url TEXT,
            file_size_bytes BIGINT DEFAULT 0,
            is_latest BOOLEAN DEFAULT FALSE,
            created_by UUID REFERENCES users(id) ON DELETE SET NULL,
            created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
        );
        CREATE INDEX IF NOT EXISTS idx_app_releases_latest ON app_releases(is_latest);
        CREATE INDEX IF NOT EXISTS idx_app_releases_created ON app_releases(created_at DESC);
      `);

      try {
        await this.pool.query(`
          INSERT INTO app_releases (version_name, build_number, release_notes, file_path, download_url, file_size_bytes, is_latest)
          SELECT '1.0.30', 2030, 'Field-level custom geofence radius slider and perimeter preview for project sites, allowing customized attendance perimeters up to 2500m.', 'GW-Project-v1.0.30.apk', 'https://github.com/Mehedi7754/expense_tracking_prd/releases/download/v1.0.30/GW-Project-v1.0.30.apk', 36943868, TRUE
          WHERE NOT EXISTS (SELECT 1 FROM app_releases WHERE build_number >= 2030);

        `);
      } catch (releaseErr: any) {
        this.logger.warn(`Failed to auto-seed app release: ${releaseErr.message}`);
      }

    } catch (err: any) {
      this.logger.error(`Database connection failed: ${err.message}`, err.stack);
      throw err;
    }
  }

  async ping(): Promise<boolean> {
    try {
      await this.pool.query('SELECT 1');
      return true;
    } catch (_) {
      return false;
    }
  }

  async onModuleDestroy() {
    await this.pool.end();
    this.logger.log('Database connection pool closed');
  }

  async query<T extends QueryResultRow = any>(text: string, params: any[] = []): Promise<QueryResult<T>> {
    const start = Date.now();
    try {
      const res = await this.pool.query<T>(text, params);
      const duration = Date.now() - start;
      if (duration > 150) {
        this.logger.warn(`Slow query (${duration}ms): ${text}`);
      }
      return res;
    } catch (err: any) {
      this.logger.error(`Query error in: ${text} -> ${err.message}`);
      throw err;
    }
  }

  async transaction<T>(callback: (client: PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await callback(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }
}
