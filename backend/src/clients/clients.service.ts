import { Injectable } from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

@Injectable()
export class ClientsService {
  constructor(private readonly db: DatabaseService) {}

  async findAll() {
    const res = await this.db.query(
      `SELECT c.*, u.full_name AS responsible_user_name
       FROM clients c
       LEFT JOIN users u ON u.id = c.responsible_user_id
       ORDER BY c.name ASC`,
    );
    return res.rows.map((r) => ({
      id: r.id,
      clientCode: r.client_code || '',
      name: r.name,
      clientType: r.client_type,
      contactPerson: r.contact_person,
      email: r.email,
      phone: r.phone,
      binNumber: r.bin_number || '',
      tinNumber: r.tin_number || '',
      status: r.status || 'active',
      responsibleUserId: r.responsible_user_id || null,
      responsibleUserName: r.responsible_user_name || '',
      address: r.address || '',
      notes: r.notes || '',
    }));
  }

  async create(data: any) {
    const typeRaw = String(data.clientType || data.client_type || 'private').toLowerCase();
    const validType = ['government', 'private', 'ngo', 'international', 'other'].includes(typeRaw) ? typeRaw : 'private';
    const res = await this.db.query(
      `INSERT INTO clients (client_code, name, client_type, contact_person, email, phone, bin_number, tin_number, status, responsible_user_id, address, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
       RETURNING *`,
      [
        data.clientCode || `GW-CL-${String(Date.now()).slice(-4)}`,
        data.name,
        validType,
        data.contactPerson || data.contact_person || 'Primary Contact',
        data.email || null,
        data.phone || null,
        data.binNumber || null,
        data.tinNumber || null,
        data.status || 'active',
        data.responsibleUserId || null,
        data.address || null,
        data.notes || null,
      ],
    );
    const r = res.rows[0];
    return {
      id: r.id,
      clientCode: r.client_code || '',
      name: r.name,
      clientType: r.client_type,
      contactPerson: r.contact_person,
      email: r.email,
      phone: r.phone,
      binNumber: r.bin_number || '',
      tinNumber: r.tin_number || '',
      status: r.status || 'active',
      responsibleUserId: r.responsible_user_id || null,
      address: r.address || '',
      notes: r.notes || '',
    };
  }
}
