import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ScheduleModule } from '@nestjs/schedule';
import { DatabaseModule } from './database/database.module';
import { AuthModule } from './auth/auth.module';
import { ProjectsModule } from './projects/projects.module';
import { ExpensesModule } from './expenses/expenses.module';
import { CategoriesModule } from './categories/categories.module';
import { ClientsModule } from './clients/clients.module';
import { TasksModule } from './tasks/tasks.module';
import { AuditLogsModule } from './audit-logs/audit-logs.module';
import { NotificationsModule } from './notifications/notifications.module';
import { HealthModule } from './health/health.module';
import { UsersModule } from './users/users.module';
import { UploadsModule } from './uploads/uploads.module';
import { AttendanceModule } from './attendance/attendance.module';
import { SalaryModule } from './salary/salary.module';
import { EmailModule } from './email/email.module';
import { ChatModule } from './chat/chat.module';
import { AppReleasesModule } from './app-releases/app-releases.module';
import { AdminModule } from './admin/admin.module';
import { HrWorkflowsModule } from './hr-workflows/hr-workflows.module';
import { ErpOperationsModule } from './erp-operations/erp-operations.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: ['.env'],
    }),
    ScheduleModule.forRoot(),
    DatabaseModule,
    AuthModule,
    UsersModule,
    ProjectsModule,
    ExpensesModule,
    CategoriesModule,
    ClientsModule,
    TasksModule,
    AuditLogsModule,
    NotificationsModule,
    HealthModule,
    UploadsModule,
    AttendanceModule,
    SalaryModule,
    EmailModule,
    ChatModule,
    AppReleasesModule,
    AdminModule,
    HrWorkflowsModule,
    ErpOperationsModule,
  ],
})
export class AppModule {}
