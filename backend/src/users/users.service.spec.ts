import { BadRequestException } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';
import { UsersService } from './users.service';

describe('UsersService department merging', () => {
  it('moves staff to the selected canonical department before removing the duplicate', async () => {
    const client = { query: jest.fn()
      .mockResolvedValueOnce({ rows: [{ id: 'source-id', name: 'Survy' }, { id: 'target-id', name: 'Survey' }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] }) };
    const db = {
      transaction: jest.fn(async (callback: (transactionClient: any) => Promise<unknown>) => callback(client)),
    };
    const service = new UsersService(db as unknown as DatabaseService, {} as any, {} as any);

    await expect(service.mergeDepartments('source-id', 'target-id')).resolves.toEqual({ id: 'target-id', name: 'Survey' });
    expect(client.query.mock.calls[1]).toEqual([
      'UPDATE users SET department = $1, updated_at = NOW() WHERE LOWER(TRIM(department)) = LOWER($2)',
      ['Survey', 'Survy'],
    ]);
    expect(client.query.mock.calls[2]).toEqual(['DELETE FROM departments WHERE id = $1', ['source-id']]);
  });

  it('rejects merging a department into itself', async () => {
    const db = { transaction: jest.fn() };
    const service = new UsersService(db as unknown as DatabaseService, {} as any, {} as any);
    await expect(service.mergeDepartments('same', 'same')).rejects.toBeInstanceOf(BadRequestException);
    expect(db.transaction).not.toHaveBeenCalled();
  });
});

describe('UsersService department overview', () => {
  const departments = [{ id: 'survey-id', name: 'Survey', employeeCount: 2 }];
  const members = [{ id: 'member-id', full_name: 'Team Member', department: 'Survey', designation: 'Surveyor', avatar_url: null, is_active: true }];

  it('limits an employee directory view to the department stored in the database', async () => {
    const db = { query: jest.fn()
      .mockResolvedValueOnce({ rows: [{ department: 'Survey' }] })
      .mockResolvedValueOnce({ rows: members }) };
    const service = new UsersService(db as unknown as DatabaseService, {} as any, {} as any);
    jest.spyOn(service, 'getDepartments').mockResolvedValue(departments);

    const result = await service.getDepartmentOverview({ id: 'member-id', role: 'project_member' });

    expect(db.query.mock.calls[0]).toEqual(['SELECT department FROM users WHERE id = $1', ['member-id']]);
    expect(db.query.mock.calls[1][0]).toContain('WHERE LOWER(TRIM(department)) = LOWER(TRIM($1::text))');
    expect(db.query.mock.calls[1][1]).toEqual(['Survey']);
    expect(result).toEqual({
      departments, ownDepartment: 'Survey', canManage: false,
      members: [{ id: 'member-id', name: 'Team Member', department: 'Survey', designation: 'Surveyor', avatarUrl: null, isActive: true }],
    });
  });

  it('allows an admin to inspect all department members', async () => {
    const db = { query: jest.fn().mockResolvedValue({ rows: members }) };
    const service = new UsersService(db as unknown as DatabaseService, {} as any, {} as any);
    jest.spyOn(service, 'getDepartments').mockResolvedValue(departments);

    const result = await service.getDepartmentOverview({ id: 'admin-id', role: 'admin' });

    expect(db.query).toHaveBeenCalledTimes(1);
    expect(db.query.mock.calls[0][0]).not.toContain('WHERE LOWER(TRIM(department))');
    expect(result.canManage).toBe(true);
    expect(result.members).toHaveLength(1);
  });

  it('does not expose other unassigned employees when the viewer has no department', async () => {
    const db = { query: jest.fn().mockResolvedValue({ rows: [{ department: null }] }) };
    const service = new UsersService(db as unknown as DatabaseService, {} as any, {} as any);
    jest.spyOn(service, 'getDepartments').mockResolvedValue(departments);

    const result = await service.getDepartmentOverview({ id: 'member-id', role: 'project_member' });

    expect(db.query).toHaveBeenCalledTimes(1);
    expect(result.members).toEqual([]);
  });
});
