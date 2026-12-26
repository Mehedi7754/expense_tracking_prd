import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';
import { HrWorkflowsService } from './hr-workflows.service';

describe('HrWorkflowsService safeguards', () => {
  const admin = { id: '11111111-1111-4111-8111-111111111111', role: 'main_admin' };
  const member = { id: '22222222-2222-4222-8222-222222222222', role: 'project_member' };
  let query: jest.Mock;
  let transaction: jest.Mock;
  let service: HrWorkflowsService;

  beforeEach(() => {
    query = jest.fn();
    transaction = jest.fn(async (callback) => callback({ query }));
    service = new HrWorkflowsService({ query, transaction } as unknown as DatabaseService);
  });

  it('rejects invalid timesheet hours before touching persistence', async () => {
    await expect(service.createTimesheet(member, { workDate: '2026-12-01', hours: 25, workSummary: 'Field survey' })).rejects.toBeInstanceOf(BadRequestException);
    expect(transaction).not.toHaveBeenCalled();
  });

  it('caps total hours across multiple timesheet entries for a day', async () => {
    query.mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rowCount: 1, rows: [{ id: member.id }] })
      .mockResolvedValueOnce({ rows: [{ hours: 20 }] });
    await expect(service.createTimesheet(member, { workDate: '2026-12-01', hours: 5, workSummary: 'Field survey' })).rejects.toBeInstanceOf(BadRequestException);
    expect(query).toHaveBeenCalledTimes(3);
  });

  it('prevents approving an advance requested by the same administrator', async () => {
    query.mockResolvedValue({ rowCount: 0, rows: [] });
    await expect(service.decideAdvance(admin, '33333333-3333-4333-8333-333333333333', { status: 'approved' })).rejects.toBeInstanceOf(BadRequestException);
    expect(query.mock.calls[0][0]).toContain('user_id<>$2');
  });

  it('rejects advance approval by a regular employee', async () => {
    await expect(service.decideAdvance(member, '33333333-3333-4333-8333-333333333333', { status: 'approved' })).rejects.toBeInstanceOf(ForbiddenException);
    expect(query).not.toHaveBeenCalled();
  });
});
