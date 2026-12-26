import { Body, Controller, Get, Param, Patch, Post, Query, Request, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { RolesGuard } from '../auth/roles.guard';
import { HrWorkflowsService } from './hr-workflows.service';

@UseGuards(JwtAuthGuard, RolesGuard)
@Controller('hr-workflows')
export class HrWorkflowsController {
  constructor(private readonly service: HrWorkflowsService) {}

  @Get('timesheets')
  timesheets(@Request() request: any, @Query('month') month?: string) { return this.service.timesheets(request.user, month); }
  @Post('timesheets')
  createTimesheet(@Request() request: any, @Body() body: Record<string, unknown>) { return this.service.createTimesheet(request.user, body); }
  @Patch('timesheets/:id/review')
  reviewTimesheet(@Request() request: any, @Param('id') id: string, @Body() body: Record<string, unknown>) { return this.service.reviewTimesheet(request.user, id, body); }

  @Get('allocations')
  allocations(@Request() request: any, @Query('month') month?: string) { return this.service.allocations(request.user, month); }
  @Post('allocations')
  saveAllocation(@Request() request: any, @Body() body: Record<string, unknown>) { return this.service.saveAllocation(request.user, body); }

  @Get('advances')
  advances(@Request() request: any) { return this.service.advances(request.user); }
  @Post('advances')
  requestAdvance(@Request() request: any, @Body() body: Record<string, unknown>) { return this.service.requestAdvance(request.user, body); }
  @Patch('advances/:id')
  updateAdvance(@Request() request: any, @Param('id') id: string, @Body() body: Record<string, unknown>) { return this.service.updateAdvance(request.user, id, body); }
  @Patch('advances/:id/decision')
  decideAdvance(@Request() request: any, @Param('id') id: string, @Body() body: Record<string, unknown>) { return this.service.decideAdvance(request.user, id, body); }
  @Post('advances/:id/settlements')
  settleAdvance(@Request() request: any, @Param('id') id: string, @Body() body: Record<string, unknown>) { return this.service.settleAdvance(request.user, id, body); }
}
