import { Module } from '@nestjs/common';
import { HrWorkflowsController } from './hr-workflows.controller';
import { HrWorkflowsService } from './hr-workflows.service';

@Module({ controllers: [HrWorkflowsController], providers: [HrWorkflowsService] })
export class HrWorkflowsModule {}
