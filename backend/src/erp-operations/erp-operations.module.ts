import { Module } from '@nestjs/common';
import { DatabaseModule } from '../database/database.module';
import { ErpOperationsController } from './erp-operations.controller';
import { ErpOperationsService } from './erp-operations.service';

@Module({
  imports: [DatabaseModule],
  controllers: [ErpOperationsController],
  providers: [ErpOperationsService],
  exports: [ErpOperationsService],
})
export class ErpOperationsModule {}
