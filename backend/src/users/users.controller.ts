import {
  Controller,
  Get,
  Post,
  Put,
  Patch,
  Delete,
  Param,
  Body,
  Query,
  UseGuards,
  Request,
  ForbiddenException,
} from '@nestjs/common';
import { UsersService } from './users.service';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { RolesGuard } from '../auth/roles.guard';
import { Roles } from '../auth/roles.decorator';

@UseGuards(JwtAuthGuard, RolesGuard)
@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get()
  async getUsers(@Query('q') q?: string) {
    return this.usersService.findAll(q);
  }

  @Get('search')
  async searchUsers(@Query('email') email?: string, @Query('q') q?: string) {
    if (email) {
      const user = await this.usersService.findByEmail(email);
      return user ? [user] : [];
    }
    return this.usersService.findAll(q);
  }

  @Get('departments')
  async getDepartments() {
    return this.usersService.getDepartments();
  }

  @Get('departments/overview')
  async getDepartmentOverview(@Request() req: any) {
    return this.usersService.getDepartmentOverview(req.user);
  }

  @Roles('main_admin', 'admin')
  @Post('departments')
  async createDepartment(@Body('name') name: string) {
    return this.usersService.createDepartment(name);
  }

  @Roles('main_admin', 'admin')
  @Patch('departments/:id')
  async renameDepartment(@Param('id') id: string, @Body('name') name: string) {
    return this.usersService.renameDepartment(id, name);
  }

  @Roles('main_admin', 'admin')
  @Post('departments/:id/merge')
  async mergeDepartment(@Param('id') id: string, @Body('targetDepartmentId') targetDepartmentId: string) {
    return this.usersService.mergeDepartments(id, targetDepartmentId);
  }

  @Get(':id')
  async getUser(@Param('id') id: string) {
    return this.usersService.findOne(id);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Post()
  async createUser(@Body() body: any, @Request() req: any) {
    return this.usersService.create(body, req.user);
  }

  @Put(':id')
  async updateUser(@Param('id') id: string, @Body() body: any, @Request() req: any) {
    // Allow if user is admin/manager OR if they are updating their own profile
    const isSelf = req.user.id === id || req.user.email?.toLowerCase() === id.toLowerCase();
    const isManagerOrAdmin = ['main_admin', 'admin', 'project_manager'].includes(req.user.role);
    
    if (!isSelf && !isManagerOrAdmin) {
      throw new ForbiddenException('You can only update your own profile.');
    }
    
    return this.usersService.update(id, body, req.user);
  }

  @Roles('main_admin', 'admin')
  @Patch(':id/role')
  async updateRole(@Param('id') id: string, @Body('role') role: string) {
    return this.usersService.updateRole(id, role);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Patch(':id/status')
  async updateStatus(@Param('id') id: string, @Body() body: any) {
    const active = body?.isActive !== undefined ? body.isActive : (body?.is_active ?? true);
    return this.usersService.updateStatus(id, active);
  }

  @Roles('main_admin', 'admin', 'project_manager')
  @Delete(':id')
  async deleteUser(@Param('id') id: string) {
    return this.usersService.delete(id);
  }

  @Post('fcm-token')
  async registerFcmToken(
    @Request() req: any,
    @Body() body: { token: string; deviceInfo?: string },
  ) {
    return this.usersService.saveFcmToken(req.user.id, body.token, body.deviceInfo);
  }
}
