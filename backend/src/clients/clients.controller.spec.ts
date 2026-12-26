import 'reflect-metadata';
import { ROLES_KEY } from '../auth/roles.decorator';
import { ClientsController } from './clients.controller';

describe('ClientsController access', () => {
  it('limits the client directory to administrators and project managers', () => {
    expect(Reflect.getMetadata(ROLES_KEY, ClientsController.prototype.getClients)).toEqual([
      'main_admin', 'admin', 'project_manager',
    ]);
  });
});
