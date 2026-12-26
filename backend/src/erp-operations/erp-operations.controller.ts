import {
  Controller,
  Get,
  Post,
  Put,
  Patch,
  Delete,
  Body,
  Param,
  Query,
  Request,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { RolesGuard } from '../auth/roles.guard';
import { Roles } from '../auth/roles.decorator';
import { ErpOperationsService } from './erp-operations.service';

@UseGuards(JwtAuthGuard, RolesGuard)
@Controller('erp')
export class ErpOperationsController {
  constructor(private readonly erpService: ErpOperationsService) {}

  // 1. Project Tracking
  @Get('project-tracking')
  getProjectTracking(@Query('projectId') projectId: string, @Request() req: any) {
    return this.erpService.getProjectTracking(projectId, req.user);
  }

  @Roles('main_admin', 'admin')
  @Post('project-documents')
  createProjectDocument(@Body() body: any, @Request() req: any) {
    return this.erpService.createProjectDocument(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Patch('project-documents/:id/review')
  reviewProjectDocument(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    return this.erpService.reviewProjectDocument(id, body, req.user);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post('project-milestones')
  createMilestone(@Body() body: any) {
    return this.erpService.createMilestone(body);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Patch('project-milestones/:id')
  updateMilestone(@Param('id') id: string, @Body() body: any) {
    return this.erpService.updateMilestone(id, body);
  }

  @Roles('main_admin', 'admin', 'project_manager', 'project_member')
  @Post('project-deliverables')
  createDeliverable(@Body() body: any, @Request() req: any) {
    return this.erpService.createDeliverable(body, req.user);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Patch('project-deliverables/:id')
  updateDeliverable(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    return this.erpService.updateDeliverable(id, body, req.user);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post('project-risks')
  createRisk(@Body() body: any, @Request() req: any) {
    return this.erpService.createRisk(body, req.user);
  }

  // 2. Project Expenditure & Profitability (Admin / Finance Admin Only)
  @Roles('main_admin', 'admin', 'finance_manager')
  @Get('project-profitability')
  getProjectProfitability(@Query('projectId') projectId?: string) {
    return this.erpService.getProjectProfitability(projectId);
  }

  // 3. Equipment & Asset Lifecycle
  @Get('equipment')
  getEquipment() {
    return this.erpService.getEquipment();
  }

  @Roles('main_admin', 'admin')
  @Post('equipment')
  createEquipment(@Body() body: any) {
    return this.erpService.createEquipment(body);
  }

  @Roles('main_admin', 'admin')
  @Patch('equipment/:id')
  updateEquipment(@Param('id') id: string, @Body() body: any) {
    return this.erpService.updateEquipment(id, body);
  }

  @Roles('main_admin', 'admin')
  @Delete('equipment/:id')
  deleteEquipment(@Param('id') id: string) {
    return this.erpService.deleteEquipment(id);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post('equipment/:id/checkout')
  checkoutEquipment(@Param('id') id: string, @Body() body: any) {
    return this.erpService.checkoutEquipment(id, body);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post('equipment/:id/checkin')
  checkinEquipment(@Param('id') id: string, @Body() body: any) {
    return this.erpService.checkinEquipment(id, body);
  }

  @Post('equipment/:id/maintenance')
  addEquipmentMaintenance(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    return this.erpService.addEquipmentMaintenance(id, body, req.user);
  }

  // 4. CRM, Clients & Billing (STRICT ADMIN ONLY)
  @Roles('main_admin', 'admin')
  @Get('crm')
  getCrmWorkspace() {
    return this.erpService.getCrmWorkspace();
  }

  @Roles('main_admin', 'admin')
  @Patch('crm/clients/:id')
  updateClient(@Param('id') id: string, @Body() body: any) {
    return this.erpService.updateClient(id, body);
  }

  @Roles('main_admin', 'admin')
  @Post('crm/contracts')
  createContract(@Body() body: any) {
    return this.erpService.createContract(body);
  }

  @Roles('main_admin', 'admin')
  @Post('crm/invoices')
  createInvoice(@Body() body: any, @Request() req: any) {
    return this.erpService.createInvoice(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Post('crm/payments')
  recordClientPayment(@Body() body: any, @Request() req: any) {
    return this.erpService.recordClientPayment(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Post('crm/tenders')
  createTender(@Body() body: any) {
    return this.erpService.createTender(body);
  }

  @Roles('main_admin', 'admin')
  @Post('crm/followups')
  createFollowup(@Body() body: any, @Request() req: any) {
    return this.erpService.createFollowup(body, req.user);
  }

  // 5. Central Multi-Stage Approvals
  @Roles('main_admin', 'admin', 'project_manager', 'finance_manager', 'finance')
  @Get('approvals')
  getCentralApprovals() {
    return this.erpService.getCentralApprovals();
  }

  @Roles('main_admin', 'admin', 'project_manager', 'finance_manager')
  @Post('approvals/decision')
  executeApprovalDecision(@Body() body: any, @Request() req: any) {
    return this.erpService.executeApprovalDecision(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Put('approvals/rules')
  saveApprovalRule(@Body() body: any) {
    return this.erpService.saveApprovalRule(body);
  }

  // 6. Expense Payment Recording (Approval != Payment)
  @Roles('main_admin', 'admin', 'finance_manager', 'finance')
  @Patch('expenses/:id/payment')
  recordExpensePayment(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    return this.erpService.recordExpensePayment(id, body, req.user);
  }

  // 7. VAT, Tax & Audit (STRICT ADMIN / FINANCE ADMIN ONLY)
  @Roles('main_admin', 'admin', 'finance_manager')
  @Get('tax-compliance')
  getTaxCompliance(@Query('period') period?: string) {
    return this.erpService.getTaxCompliance(period);
  }

  @Roles('main_admin', 'admin', 'finance_manager')
  @Post('tax-compliance/transactions')
  createTaxTransaction(@Body() body: any, @Request() req: any) {
    return this.erpService.createTaxTransaction(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Post('tax-compliance/transactions/:id/reverse')
  reverseTaxTransaction(@Param('id') id: string, @Body('reason') reason: string, @Request() req: any) {
    return this.erpService.reverseTaxTransaction(id, reason, req.user);
  }

  // 8. Chat Metadata, Communications Hub, Reports Hub, Company Settings & Executive Dashboard
  @Get('chat/channels-meta')
  getChatChannelMetadata() {
    return this.erpService.getChatChannelMetadata();
  }

  @Post('chat/groups')
  createCustomChatGroup(@Body() body: any, @Request() req: any) {
    return this.erpService.createCustomChatGroup(body, req.user);
  }

  @Patch('chat/channels/:id')
  updateChatChannelMeta(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    return this.erpService.updateChatChannelMeta(id, body, req.user);
  }

  @Get('communications')
  getCommunicationsHub() {
    return this.erpService.getCommunicationsHub();
  }

  @Roles('main_admin', 'admin')
  @Post('announcements')
  createAnnouncement(@Body() body: any, @Request() req: any) {
    return this.erpService.createAnnouncement(body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Delete('announcements/:id')
  deleteAnnouncement(@Param('id') id: string) {
    return this.erpService.deleteAnnouncement(id);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post('calendar-events')
  createCalendarEvent(@Body() body: any, @Request() req: any) {
    return this.erpService.createCalendarEvent(body, req.user);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Delete('calendar-events/:id')
  deleteCalendarEvent(@Param('id') id: string) {
    return this.erpService.deleteCalendarEvent(id);
  }

  @Roles('main_admin', 'admin', 'project_manager', 'finance_manager', 'finance')
  @Get('reports-hub')
  getReportsHub() {
    return this.erpService.getReportsHub();
  }

  @Roles('main_admin', 'admin', 'finance_manager')
  @Post('report-schedules')
  createReportSchedule(@Body() body: any, @Request() req: any) {
    return this.erpService.createReportSchedule(body, req.user);
  }

  @Roles('main_admin', 'admin', 'finance_manager')
  @Patch('report-schedules/:id')
  toggleReportSchedule(@Param('id') id: string, @Body('isActive') isActive: boolean) {
    return this.erpService.toggleReportSchedule(id, Boolean(isActive));
  }

  @Get('company-settings')
  getCompanySettings() {
    return this.erpService.getCompanySettings();
  }

  @Roles('main_admin', 'admin')
  @Put('company-settings')
  updateCompanySettings(@Body() body: any, @Request() req: any) {
    return this.erpService.updateCompanySettings(body, req.user);
  }

  @Roles('main_admin', 'admin', 'finance_manager', 'project_manager')
  @Get('executive-dashboard')
  getExecutiveDashboard() {
    return this.erpService.getExecutiveDashboard();
  }

  @Get('survey-logs')
  getSurveyLogs() {
    return this.erpService.getSurveyLogs();
  }

  @Post('survey-logs')
  createSurveyLog(@Body() body: any, @Request() req: any) {
    return this.erpService.createSurveyLog(body, req.user);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Patch('survey-logs/:id/decision')
  decideSurveyLog(@Param('id') id: string, @Body('status') status: string) {
    return this.erpService.decideSurveyLog(id, status);
  }
}
