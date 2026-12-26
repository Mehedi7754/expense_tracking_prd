import {
  Injectable,
  ForbiddenException,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';
import { DatabaseService } from '../database/database.service';

@Injectable()
export class ErpOperationsService {
  constructor(private readonly db: DatabaseService) {}

  private isoDate(val: any): string | null {
    if (!val) return null;
    if (val instanceof Date) return val.toISOString().slice(0, 10);
    return String(val).slice(0, 10);
  }

  private async logAudit(actorId: string, action: string, entityType: string, entityId: string, details: any = {}) {
    try {
      await this.db.query(
        `INSERT INTO audit_logs (user_id, action, entity_type, entity_id, details)
         VALUES ($1, $2, $3, $4, $5)`,
        [actorId, action, entityType, entityId, JSON.stringify(details)],
      );
    } catch {
      // Fallback if audit_logs columns differ slightly
    }
  }

  // =========================================================================
  // 1. PROJECT TRACKING (Documents, Milestones, Deliverables, Risks)
  // =========================================================================
  async getProjectTracking(projectId: string | undefined, user: any) {
    const isAdmin = ['main_admin', 'admin'].includes(user?.role);
    const params: any[] = [];
    const whereProj = projectId && projectId !== 'all' ? `WHERE x.project_id = $1` : '';
    if (whereProj) params.push(projectId);

    const [docsRes, msRes, delRes, riskRes] = await Promise.all([
      isAdmin
        ? this.db.query(
            `SELECT x.*, p.name AS project_name, p.project_code,
                    u1.full_name AS uploaded_by_name, u2.full_name AS reviewed_by_name
             FROM project_documents x
             JOIN projects p ON p.id = x.project_id
             LEFT JOIN users u1 ON u1.id = x.uploaded_by
             LEFT JOIN users u2 ON u2.id = x.reviewed_by
             ${whereProj}
             ORDER BY x.created_at DESC`,
            params,
          )
        : Promise.resolve({ rows: [] }),
      this.db.query(
        `SELECT x.*, p.name AS project_name, p.project_code
         FROM project_milestones x
         JOIN projects p ON p.id = x.project_id
         ${whereProj}
         ORDER BY x.sort_order ASC, x.due_date ASC`,
        params,
      ),
      this.db.query(
        `SELECT x.*, p.name AS project_name, p.project_code, u.full_name AS submitted_by_name
         FROM project_deliverables x
         JOIN projects p ON p.id = x.project_id
         LEFT JOIN users u ON u.id = x.submitted_by
         ${whereProj}
         ORDER BY x.planned_date ASC`,
        params,
      ),
      this.db.query(
        `SELECT x.*, p.name AS project_name, p.project_code, u.full_name AS owner_name
         FROM project_risks x
         JOIN projects p ON p.id = x.project_id
         LEFT JOIN users u ON u.id = x.owner_id
         ${whereProj}
         ORDER BY x.created_at DESC`,
        params,
      ),
    ]);

    return {
      isAdminRepositoryAllowed: isAdmin,
      documents: docsRes.rows.map((r) => ({
        id: r.id,
        projectId: r.project_id,
        projectCode: r.project_code,
        projectName: r.project_name,
        folderCategory: r.folder_category,
        checklistKey: r.checklist_key,
        documentName: r.document_name,
        versionNumber: Number(r.version_number || 1),
        versionLabel: r.version_label || 'v1.0',
        fileUrl: r.file_url,
        fileSizeBytes: Number(r.file_size_bytes || 0),
        mimeType: r.mime_type,
        status: r.status,
        uploadedBy: r.uploaded_by,
        uploadedByName: r.uploaded_by_name || 'System Admin',
        reviewedByName: r.reviewed_by_name || null,
        reviewNote: r.review_note || '',
        createdAt: r.created_at,
      })),
      milestones: msRes.rows.map((r) => ({
        id: r.id,
        projectId: r.project_id,
        projectCode: r.project_code,
        projectName: r.project_name,
        milestoneCode: r.milestone_code,
        title: r.title,
        workstream: r.workstream,
        startDate: this.isoDate(r.start_date),
        dueDate: this.isoDate(r.due_date),
        completedDate: this.isoDate(r.completed_date),
        progressPct: Number(r.progress_pct || 0),
        status: r.status,
        blockerNote: r.blocker_note || '',
        sortOrder: Number(r.sort_order || 0),
      })),
      deliverables: delRes.rows.map((r) => ({
        id: r.id,
        projectId: r.project_id,
        projectCode: r.project_code,
        projectName: r.project_name,
        milestoneId: r.milestone_id,
        deliverableCode: r.deliverable_code,
        title: r.title,
        deliverableType: r.deliverable_type,
        plannedDate: this.isoDate(r.planned_date),
        submittedDate: this.isoDate(r.submitted_date),
        submittedByName: r.submitted_by_name || '—',
        internalStatus: r.internal_status,
        clientApprovalStatus: r.client_approval_status,
        clientFeedback: r.client_feedback || '',
        packageItems: Array.isArray(r.package_items) ? r.package_items : [],
        fileUrl: r.file_url || '',
      })),
      risks: riskRes.rows.map((r) => ({
        id: r.id,
        projectId: r.project_id,
        projectCode: r.project_code,
        projectName: r.project_name,
        area: r.area,
        causeDescription: r.cause_description,
        severity: r.severity,
        mitigationPlan: r.mitigation_plan || '',
        mitigationStatus: r.mitigation_status,
        ownerId: r.owner_id,
        ownerName: r.owner_name || 'Project Lead',
      })),
    };
  }

  async createProjectDocument(data: any, user: any) {
    if (!['main_admin', 'admin'].includes(user?.role)) {
      throw new ForbiddenException('Project Document Repository is restricted to Administrators');
    }
    if (!data.projectId || !data.documentName) {
      throw new BadRequestException('projectId and documentName are required');
    }
    // Non-overwriting version increment rule
    const prev = await this.db.query(
      `SELECT id, version_number FROM project_documents
       WHERE project_id = $1 AND LOWER(document_name) = LOWER($2)
       ORDER BY version_number DESC LIMIT 1`,
      [data.projectId, data.documentName],
    );
    const nextVer = prev.rows[0] ? Number(prev.rows[0].version_number) + 1 : 1;
    const verLabel = data.versionLabel || `v1.${nextVer - 1}`;
    const res = await this.db.query(
      `INSERT INTO project_documents
       (project_id, folder_category, checklist_key, document_name, version_number, version_label, parent_document_id, file_url, file_size_bytes, mime_type, status, uploaded_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) RETURNING *`,
      [
        data.projectId,
        data.folderCategory || 'Technical Reports',
        data.checklistKey || null,
        data.documentName,
        nextVer,
        verLabel,
        prev.rows[0]?.id || null,
        data.fileUrl || '',
        Number(data.fileSizeBytes || 0),
        data.mimeType || 'application/pdf',
        data.status || 'submitted',
        user.id,
      ],
    );
    return res.rows[0];
  }

  async reviewProjectDocument(id: string, body: any, user: any) {
    if (!['main_admin', 'admin'].includes(user?.role)) {
      throw new ForbiddenException('Only Administrators can approve or review repository documents');
    }
    const res = await this.db.query(
      `UPDATE project_documents
       SET status = $1, review_note = $2, reviewed_by = $3, reviewed_at = NOW()
       WHERE id = $4 RETURNING *`,
      [body.status || 'approved', body.reviewNote || '', user.id, id],
    );
    if (!res.rows[0]) throw new NotFoundException('Document not found');
    await this.logAudit(user.id, `document_${body.status}`, 'project_document', id, body);
    return res.rows[0];
  }

  async createMilestone(data: any) {
    const res = await this.db.query(
      `INSERT INTO project_milestones
       (project_id, milestone_code, title, workstream, start_date, due_date, progress_pct, status, blocker_note, sort_order)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
      [
        data.projectId,
        data.milestoneCode || `M${Math.floor(Math.random() * 9) + 1}`,
        data.title,
        data.workstream || 'Field Survey',
        data.startDate,
        data.dueDate,
        Number(data.progressPct || 0),
        data.status || 'upcoming',
        data.blockerNote || null,
        Number(data.sortOrder || 1),
      ],
    );
    return res.rows[0];
  }

  async updateMilestone(id: string, data: any) {
    const res = await this.db.query(
      `UPDATE project_milestones
       SET title = COALESCE($1, title),
           workstream = COALESCE($2, workstream),
           due_date = COALESCE($3, due_date),
           progress_pct = COALESCE($4, progress_pct),
           status = COALESCE($5, status),
           blocker_note = COALESCE($6, blocker_note),
           completed_date = CASE WHEN $5 = 'completed' THEN CURRENT_DATE ELSE completed_date END
       WHERE id = $7 RETURNING *`,
      [data.title ?? null, data.workstream ?? null, data.dueDate ?? null, data.progressPct ?? null, data.status ?? null, data.blockerNote ?? null, id],
    );
    return res.rows[0];
  }

  async createDeliverable(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO project_deliverables
       (project_id, milestone_id, deliverable_code, title, deliverable_type, planned_date, submitted_date, submitted_by, internal_status, client_approval_status, client_feedback, package_items, file_url)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
      [
        data.projectId,
        data.milestoneId || null,
        data.deliverableCode || `DEL-${String(Date.now()).slice(-3)}`,
        data.title,
        data.deliverableType || 'Report',
        data.plannedDate,
        data.submittedDate || null,
        data.submittedDate ? user.id : null,
        data.internalStatus || 'pending',
        data.clientApprovalStatus || 'pending',
        data.clientFeedback || null,
        JSON.stringify(Array.isArray(data.packageItems) ? data.packageItems : []),
        data.fileUrl || null,
      ],
    );
    return res.rows[0];
  }

  async updateDeliverable(id: string, data: any, user: any) {
    const res = await this.db.query(
      `UPDATE project_deliverables
       SET internal_status = COALESCE($1, internal_status),
           client_approval_status = COALESCE($2, client_approval_status),
           client_feedback = COALESCE($3, client_feedback),
           file_url = COALESCE($4, file_url),
           submitted_date = CASE WHEN $1 IN ('submitted','approved') AND submitted_date IS NULL THEN CURRENT_DATE ELSE submitted_date END,
           submitted_by = CASE WHEN $1 IN ('submitted','approved') AND submitted_by IS NULL THEN $5 ELSE submitted_by END,
           reviewer_id = $5,
           reviewed_at = NOW()
       WHERE id = $6 RETURNING *`,
      [data.internalStatus ?? null, data.clientApprovalStatus ?? null, data.clientFeedback ?? null, data.fileUrl ?? null, user.id, id],
    );
    return res.rows[0];
  }

  async createRisk(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO project_risks (project_id, area, cause_description, severity, mitigation_plan, mitigation_status, owner_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [
        data.projectId,
        data.area,
        data.causeDescription,
        data.severity || 'medium',
        data.mitigationPlan || '',
        data.mitigationStatus || 'open',
        data.ownerId || user.id,
      ],
    );
    return res.rows[0];
  }

  // =========================================================================
  // 2. PROJECT EXPENDITURE & PROFITABILITY (Slide P43 — Admin / Finance Admin)
  // =========================================================================
  async getProjectProfitability(projectId: string | undefined) {
    const params: any[] = [];
    const filterSql = projectId && projectId !== 'all' ? `WHERE p.id = $1` : '';
    if (filterSql) params.push(projectId);

    const projectsRes = await this.db.query(
      `SELECT p.*,
        COALESCE((SELECT SUM(c.variation_value) FROM client_contracts c WHERE c.project_id = p.id), 0) AS contract_variations,
        COALESCE((SELECT SUM(inv.total_amount) FROM client_invoices inv WHERE inv.project_id = p.id AND inv.status <> 'cancelled'), 0) AS invoiced_revenue,
        COALESCE((SELECT SUM(inv.vat_amount) FROM client_invoices inv WHERE inv.project_id = p.id AND inv.status <> 'cancelled'), 0) AS invoiced_vat,
        COALESCE((SELECT SUM(inv.received_amount) FROM client_invoices inv WHERE inv.project_id = p.id AND inv.status <> 'cancelled'), p.amount_received, 0) AS collected_cash,
        COALESCE((SELECT SUM(e.amount) FROM expenses e WHERE e.project_id = p.id AND e.status = 'approved'), 0) AS direct_expenses,
        COALESCE((SELECT SUM(psa.amount) FROM project_salary_allocations psa WHERE psa.project_id = p.id), 0) AS allocated_salaries,
        COALESCE((SELECT SUM(eas.amount) FROM employee_advance_settlements eas JOIN employee_advances ea ON ea.id = eas.advance_id WHERE ea.project_id = p.id), 0) AS settled_advances,
        COALESCE((SELECT SUM(eul.usage_days * eul.daily_charge_bdt) FROM equipment_usage_logs eul WHERE eul.project_id = p.id), 0) AS equipment_cost
       FROM projects p
       ${filterSql}
       ORDER BY p.project_code ASC`,
      params,
    );

    const projects = projectsRes.rows.map((p) => {
      const contractValue = Number(p.gross_project_value || p.budget || 0);
      const variations = Number(p.contract_variations || 0);
      const taxRate = Number(p.tax_rate ?? 15);
      const vatExcludedFromContract =
        p.tax_status === 'included' && taxRate > 0
          ? Number((((contractValue + variations) * taxRate) / (100 + taxRate)).toFixed(2))
          : 0;
      const netRevenue = Number((contractValue + variations - vatExcludedFromContract).toFixed(2));
      const invoicedRevenue = Number(p.invoiced_revenue || 0);
      const collectedCash = Number(p.collected_cash || 0);
      const directExpenses = Number(p.direct_expenses || 0);
      const allocatedSalaries = Number(p.allocated_salaries || 0);
      const settledAdvances = Number(p.settled_advances || 0);
      const equipmentCost = Number(p.equipment_cost || 0);
      const totalCost = Number((directExpenses + allocatedSalaries + settledAdvances + equipmentCost).toFixed(2));
      const grossContribution = Number((netRevenue - totalCost).toFixed(2));
      const marginPct = netRevenue > 0 ? Number(((grossContribution / netRevenue) * 100).toFixed(1)) : 0;

      return {
        id: p.id,
        projectCode: p.project_code,
        name: p.name,
        clientName: p.client_name,
        serviceCategory: p.service_category || 'Survey & GIS',
        status: p.status,
        taxStatus: p.tax_status,
        taxRate,
        contractValue,
        variations,
        outputVatExcluded: vatExcludedFromContract,
        recognisedNetRevenue: netRevenue,
        invoicedRevenue,
        collectedCash,
        outstandingCollection: Math.max(0, invoicedRevenue - collectedCash),
        directExpenses,
        allocatedSalaries,
        settledAdvances,
        equipmentCost,
        totalProjectCost: totalCost,
        grossContribution,
        marginPct,
      };
    });

    // Build unified expenditure ledger
    const ledgerParams: any[] = [];
    const ledgerFilter = projectId && projectId !== 'all' ? `$1` : null;
    if (ledgerFilter) ledgerParams.push(projectId);

    const [expLedger, salLedger, eqLedger] = await Promise.all([
      this.db.query(
        `SELECT e.id, e.voucher_no, e.date, e.amount, e.vat_amount, e.vendor_name, e.note, e.status, e.payment_status,
                c.name AS category_name, p.project_code, p.name AS project_name, u.full_name AS employee_name
         FROM expenses e
         JOIN projects p ON p.id = e.project_id
         LEFT JOIN categories c ON c.id = e.category_id
         LEFT JOIN users u ON u.id = e.employee_id
         WHERE e.status = 'approved' ${ledgerFilter ? `AND e.project_id = $1` : ''}
         ORDER BY e.date DESC`,
        ledgerParams,
      ),
      this.db.query(
        `SELECT psa.id, psa.payroll_month, psa.amount, psa.notes,
                p.project_code, p.name AS project_name, u.full_name AS employee_name
         FROM project_salary_allocations psa
         JOIN projects p ON p.id = psa.project_id
         JOIN users u ON u.id = psa.user_id
         ${ledgerFilter ? `WHERE psa.project_id = $1` : ''}
         ORDER BY psa.payroll_month DESC`,
        ledgerParams,
      ),
      this.db.query(
        `SELECT eul.id, eul.checkout_at, eul.usage_days, eul.daily_charge_bdt,
                ea.asset_code, ea.name AS asset_name, p.project_code, p.name AS project_name, u.full_name AS employee_name
         FROM equipment_usage_logs eul
         JOIN equipment_assets ea ON ea.id = eul.asset_id
         JOIN projects p ON p.id = eul.project_id
         LEFT JOIN users u ON u.id = eul.user_id
         ${ledgerFilter ? `WHERE eul.project_id = $1` : ''}
         ORDER BY eul.checkout_at DESC`,
        ledgerParams,
      ),
    ]);

    const ledger = [
      ...expLedger.rows.map((r) => ({
        id: r.id,
        refCode: r.voucher_no || `EXP-${String(r.id).slice(0, 6)}`,
        date: this.isoDate(r.date),
        sourceType: 'Direct Expense',
        category: r.category_name || 'Field Expense',
        projectCode: r.project_code,
        projectName: r.project_name,
        partyOrStaff: r.vendor_name || r.employee_name,
        description: r.note || r.category_name,
        amount: Number(r.amount || 0),
        vatAmount: Number(r.vat_amount || 0),
        paymentStatus: r.payment_status || 'unpaid',
      })),
      ...salLedger.rows.map((r) => {
        const pm = this.isoDate(r.payroll_month) || '2026-12-01';
        const ym = pm.slice(0, 7);
        return {
          id: r.id,
          refCode: `SAL-${ym}`,
          date: `${ym}-25`,
          sourceType: 'Payroll Allocation',
          category: 'Salaries & Wages',
          projectCode: r.project_code,
          projectName: r.project_name,
          partyOrStaff: r.employee_name,
          description: r.notes || `Manpower salary allocation (${ym})`,
          amount: Number(r.amount || 0),
          vatAmount: 0,
          paymentStatus: 'allocated',
        };
      }),
      ...eqLedger.rows.map((r) => ({
        id: r.id,
        refCode: r.asset_code,
        date: this.isoDate(r.checkout_at),
        sourceType: 'Equipment Usage',
        category: 'Equipment & Instruments',
        projectCode: r.project_code,
        projectName: r.project_name,
        partyOrStaff: r.employee_name || 'Survey Crew',
        description: `${r.asset_name} (${r.usage_days} days @ ৳${r.daily_charge_bdt}/day)`,
        amount: Number(r.usage_days || 0) * Number(r.daily_charge_bdt || 0),
        vatAmount: 0,
        paymentStatus: 'internal_charge',
      })),
    ].sort((a, b) => String(b.date || '').localeCompare(String(a.date || '')));

    return { projects, ledger };
  }

  // =========================================================================
  // 3. EQUIPMENT & ASSET LIFECYCLE (Slide A06)
  // =========================================================================
  async getEquipment() {
    const [assetsRes, usageRes, maintRes] = await Promise.all([
      this.db.query(
        `SELECT ea.*, u.full_name AS assigned_user_name, u.employee_code AS assigned_employee_code,
                p.project_code AS assigned_project_code, p.name AS assigned_project_name
         FROM equipment_assets ea
         LEFT JOIN users u ON u.id = ea.assigned_user_id
         LEFT JOIN projects p ON p.id = ea.assigned_project_id
         ORDER BY ea.asset_code ASC`,
      ),
      this.db.query(
        `SELECT eul.*, u.full_name AS user_name, p.project_code, p.name AS project_name
         FROM equipment_usage_logs eul
         LEFT JOIN users u ON u.id = eul.user_id
         LEFT JOIN projects p ON p.id = eul.project_id
         ORDER BY eul.checkout_at DESC`,
      ),
      this.db.query(
        `SELECT em.*, u.full_name AS reported_by_name
         FROM equipment_maintenance em
         LEFT JOIN users u ON u.id = em.reported_by
         ORDER BY em.service_date DESC`,
      ),
    ]);

    const now = new Date();
    const assets = assetsRes.rows.map((a) => {
      const purchaseCost = Number(a.purchase_cost || 0);
      const salvageValue = Number(a.salvage_value || 0);
      const usefulLife = Math.max(1, Number(a.useful_life_years || 5));
      const annualDep = Number(((purchaseCost - salvageValue) / usefulLife).toFixed(2));
      const monthlyDep = Number((annualDep / 12).toFixed(2));
      const pDate = a.purchase_date ? new Date(a.purchase_date) : now;
      const monthsElapsed = Math.max(
        0,
        (now.getFullYear() - pDate.getFullYear()) * 12 + (now.getMonth() - pDate.getMonth()),
      );
      const accumulatedDep = Math.min(purchaseCost - salvageValue, Number((monthlyDep * monthsElapsed).toFixed(2)));
      const bookValue = Math.max(salvageValue, Number((purchaseCost - accumulatedDep).toFixed(2)));

      return {
        id: a.id,
        assetCode: a.asset_code,
        name: a.name,
        category: a.category,
        brandModel: a.brand_model || '',
        serialNumber: a.serial_number || '',
        purchaseDate: this.isoDate(a.purchase_date),
        purchaseCost,
        salvageValue,
        usefulLifeYears: usefulLife,
        annualDepreciation: annualDep,
        monthlyDepreciation: monthlyDep,
        accumulatedDepreciation: accumulatedDep,
        bookValue,
        warrantyExpiry: this.isoDate(a.warranty_expiry),
        nextServiceDue: this.isoDate(a.next_service_due),
        storeLocation: a.store_location,
        assignedUserId: a.assigned_user_id,
        assignedUserName: a.assigned_user_name || null,
        assignedEmployeeCode: a.assigned_employee_code || null,
        assignedProjectId: a.assigned_project_id,
        assignedProjectCode: a.assigned_project_code || null,
        assignedProjectName: a.assigned_project_name || null,
        conditionStatus: a.condition_status,
        status: a.status,
        documents: Array.isArray(a.documents) ? a.documents : [],
        notes: a.notes || '',
      };
    });

    return {
      assets,
      usageLogs: usageRes.rows.map((u) => ({
        id: u.id,
        assetId: u.asset_id,
        projectId: u.project_id,
        projectCode: u.project_code || '',
        projectName: u.project_name || 'HQ Operations',
        userId: u.user_id,
        userName: u.user_name || 'Survey Engineer',
        checkoutAt: u.checkout_at,
        checkinAt: u.checkin_at,
        usageDays: Number(u.usage_days || 1),
        dailyChargeBdt: Number(u.daily_charge_bdt || 0),
        conditionOut: u.condition_out,
        conditionIn: u.condition_in || null,
        remarks: u.remarks || '',
      })),
      maintenanceRecords: maintRes.rows.map((m) => ({
        id: m.id,
        assetId: m.asset_id,
        maintenanceType: m.maintenance_type,
        serviceDate: this.isoDate(m.service_date),
        nextDueDate: this.isoDate(m.next_due_date),
        vendorName: m.vendor_name || '',
        costBdt: Number(m.cost_bdt || 0),
        status: m.status,
        certificateUrl: m.certificate_url || '',
        description: m.description || '',
        reportedByName: m.reported_by_name || 'System Admin',
      })),
    };
  }

  async createEquipment(data: any) {
    const countRes = await this.db.query(`SELECT COUNT(*) FROM equipment_assets`);
    const nextNum = parseInt(countRes.rows[0]?.count || '0', 10) + 1;
    const code = data.assetCode || `GW-AST-${String(nextNum).padStart(4, '0')}`;
    const res = await this.db.query(
      `INSERT INTO equipment_assets
       (asset_code, name, category, brand_model, serial_number, purchase_date, purchase_cost, salvage_value, useful_life_years, warranty_expiry, next_service_due, store_location, assigned_user_id, assigned_project_id, condition_status, status, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17) RETURNING *`,
      [
        code,
        data.name,
        data.category || 'GNSS Receiver',
        data.brandModel || null,
        data.serialNumber || null,
        data.purchaseDate || null,
        Number(data.purchaseCost || 0),
        Number(data.salvageValue || 0),
        Number(data.usefulLifeYears || 5),
        data.warrantyExpiry || null,
        data.nextServiceDue || null,
        data.storeLocation || 'Main Store (Banani HQ)',
        data.assignedUserId || null,
        data.assignedProjectId || null,
        data.conditionStatus || 'excellent',
        data.assignedUserId ? 'assigned' : (data.status || 'available'),
        data.notes || null,
      ],
    );
    return res.rows[0];
  }

  async updateEquipment(id: string, data: any) {
    const res = await this.db.query(
      `UPDATE equipment_assets
       SET name = COALESCE($1, name),
           category = COALESCE($2, category),
           brand_model = COALESCE($3, brand_model),
           serial_number = COALESCE($4, serial_number),
           purchase_cost = COALESCE($5, purchase_cost),
           salvage_value = COALESCE($6, salvage_value),
           useful_life_years = COALESCE($7, useful_life_years),
           warranty_expiry = COALESCE($8, warranty_expiry),
           next_service_due = COALESCE($9, next_service_due),
           store_location = COALESCE($10, store_location),
           condition_status = COALESCE($11, condition_status),
           status = COALESCE($12, status),
           notes = COALESCE($13, notes),
           updated_at = NOW()
       WHERE id = $14 RETURNING *`,
      [
        data.name ?? null,
        data.category ?? null,
        data.brandModel ?? null,
        data.serialNumber ?? null,
        data.purchaseCost ?? null,
        data.salvageValue ?? null,
        data.usefulLifeYears ?? null,
        data.warrantyExpiry || null,
        data.nextServiceDue || null,
        data.storeLocation ?? null,
        data.conditionStatus ?? null,
        data.status ?? null,
        data.notes ?? null,
        id,
      ],
    );
    return res.rows[0];
  }

  async deleteEquipment(id: string) {
    const res = await this.db.query(`DELETE FROM equipment_assets WHERE id = $1 RETURNING id, asset_code`, [id]);
    if (!res.rows[0]) {
      throw new NotFoundException('Equipment asset not found');
    }
    return { deleted: true, id: res.rows[0].id, assetCode: res.rows[0].asset_code };
  }

  async checkoutEquipment(id: string, data: any) {
    await this.db.query(
      `UPDATE equipment_assets
       SET assigned_user_id = $1, assigned_project_id = $2, store_location = COALESCE($3, store_location), status = 'assigned', updated_at = NOW()
       WHERE id = $4`,
      [data.userId, data.projectId || null, data.storeLocation || 'Field Deployment', id],
    );
    const log = await this.db.query(
      `INSERT INTO equipment_usage_logs (asset_id, project_id, user_id, usage_days, daily_charge_bdt, condition_out, remarks)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [id, data.projectId || null, data.userId, Number(data.usageDays || 1), Number(data.dailyChargeBdt || 0), data.conditionOut || 'good', data.remarks || ''],
    );
    return log.rows[0];
  }

  async checkinEquipment(id: string, data: any) {
    const newStatus = data.conditionIn === 'damaged' ? 'damaged' : 'available';
    await this.db.query(
      `UPDATE equipment_assets
       SET assigned_user_id = NULL, assigned_project_id = NULL,
           store_location = COALESCE($1, 'Main Store (Banani HQ)'),
           condition_status = COALESCE($2, condition_status),
           status = $3, updated_at = NOW()
       WHERE id = $4`,
      [data.storeLocation || 'Main Store (Banani HQ)', data.conditionIn || 'good', newStatus, id],
    );
    await this.db.query(
      `UPDATE equipment_usage_logs
       SET checkin_at = NOW(), condition_in = $1, remarks = COALESCE($2, remarks)
       WHERE asset_id = $3 AND checkin_at IS NULL`,
      [data.conditionIn || 'good', data.remarks || null, id],
    );
    return { success: true, status: newStatus };
  }

  async addEquipmentMaintenance(id: string, data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO equipment_maintenance
       (asset_id, maintenance_type, service_date, next_due_date, vendor_name, cost_bdt, status, certificate_url, description, reported_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
      [
        id,
        data.maintenanceType || 'calibration',
        data.serviceDate || new Date().toISOString().slice(0, 10),
        data.nextDueDate || null,
        data.vendorName || '',
        Number(data.costBdt || 0),
        data.status || 'scheduled',
        data.certificateUrl || null,
        data.description || '',
        user.id,
      ],
    );
    if (data.status === 'in_progress') {
      await this.db.query(`UPDATE equipment_assets SET status = 'maintenance', updated_at = NOW() WHERE id = $1`, [id]);
    } else if (data.maintenanceType === 'damage_report') {
      await this.db.query(`UPDATE equipment_assets SET status = 'damaged', condition_status = 'damaged', updated_at = NOW() WHERE id = $1`, [id]);
    }
    return res.rows[0];
  }

  // =========================================================================
  // 4. CRM, CLIENTS & BILLING (Slide A25 — STRICT ADMIN ONLY)
  // =========================================================================
  async getCrmWorkspace() {
    const [clientsRes, contractsRes, invoicesRes, paymentsRes, tendersRes, followupsRes] = await Promise.all([
      this.db.query(
        `SELECT c.*, u.full_name AS responsible_user_name
         FROM clients c
         LEFT JOIN users u ON u.id = c.responsible_user_id
         ORDER BY c.name ASC`,
      ),
      this.db.query(
        `SELECT cc.*, c.name AS client_name, p.project_code, p.name AS project_name
         FROM client_contracts cc
         JOIN clients c ON c.id = cc.client_id
         LEFT JOIN projects p ON p.id = cc.project_id
         ORDER BY cc.created_at DESC`,
      ),
      this.db.query(
        `SELECT ci.*, c.name AS client_name, p.project_code, p.name AS project_name
         FROM client_invoices ci
         JOIN clients c ON c.id = ci.client_id
         LEFT JOIN projects p ON p.id = ci.project_id
         ORDER BY ci.issue_date DESC`,
      ),
      this.db.query(
        `SELECT cp.*, ci.invoice_number, c.name AS client_name
         FROM client_payments cp
         JOIN client_invoices ci ON ci.id = cp.invoice_id
         JOIN clients c ON c.id = cp.client_id
         ORDER BY cp.payment_date DESC`,
      ),
      this.db.query(
        `SELECT ct.*, c.name AS client_name, u.full_name AS lead_user_name
         FROM client_tenders ct
         LEFT JOIN clients c ON c.id = ct.client_id
         LEFT JOIN users u ON u.id = ct.lead_user_id
         ORDER BY ct.submission_deadline ASC`,
      ),
      this.db.query(
        `SELECT cf.*, c.name AS client_name, u.full_name AS created_by_name
         FROM crm_followups cf
         JOIN clients c ON c.id = cf.client_id
         LEFT JOIN users u ON u.id = cf.created_by
         ORDER BY cf.next_followup_date ASC NULLS LAST, cf.created_at DESC`,
      ),
    ]);

    return {
      clients: clientsRes.rows.map((r) => ({
        id: r.id,
        clientCode: r.client_code || 'GW-CL',
        name: r.name,
        clientType: r.client_type,
        contactPerson: r.contact_person || '',
        email: r.email || '',
        phone: r.phone || '',
        binNumber: r.bin_number || '',
        tinNumber: r.tin_number || '',
        status: r.status || 'active',
        responsibleUserId: r.responsible_user_id,
        responsibleUserName: r.responsible_user_name || 'Unassigned',
        address: r.address || '',
        notes: r.notes || '',
      })),
      contracts: contractsRes.rows.map((r) => ({
        id: r.id,
        contractCode: r.contract_code,
        clientId: r.client_id,
        clientName: r.client_name,
        projectId: r.project_id,
        projectCode: r.project_code || '',
        projectName: r.project_name || '',
        title: r.title,
        contractValue: Number(r.contract_value || 0),
        variationValue: Number(r.variation_value || 0),
        vatRate: Number(r.vat_rate || 0),
        vatIncluded: Boolean(r.vat_included),
        signedDate: this.isoDate(r.signed_date),
        startDate: this.isoDate(r.start_date),
        expiryDate: this.isoDate(r.expiry_date),
        retentionPct: Number(r.retention_pct || 0),
        paymentMilestones: Array.isArray(r.payment_milestones) ? r.payment_milestones : [],
        documentUrl: r.document_url || '',
        status: r.status,
      })),
      invoices: invoicesRes.rows.map((r) => ({
        id: r.id,
        invoiceNumber: r.invoice_number,
        clientId: r.client_id,
        clientName: r.client_name,
        contractId: r.contract_id,
        projectId: r.project_id,
        projectCode: r.project_code || '',
        projectName: r.project_name || '',
        milestoneLabel: r.milestone_label || '',
        issueDate: this.isoDate(r.issue_date),
        dueDate: this.isoDate(r.due_date),
        baseAmount: Number(r.base_amount || 0),
        vatAmount: Number(r.vat_amount || 0),
        totalAmount: Number(r.total_amount || 0),
        receivedAmount: Number(r.received_amount || 0),
        vdsDeducted: Number(r.vds_deducted || 0),
        aitDeducted: Number(r.ait_deducted || 0),
        outstandingAmount: Math.max(0, Number(r.total_amount || 0) - Number(r.received_amount || 0)),
        status: r.status,
        documentUrl: r.document_url || '',
      })),
      payments: paymentsRes.rows.map((r) => ({
        id: r.id,
        receiptNumber: r.receipt_number,
        invoiceId: r.invoice_id,
        invoiceNumber: r.invoice_number,
        clientId: r.client_id,
        clientName: r.client_name,
        paymentDate: this.isoDate(r.payment_date),
        paymentMethod: r.payment_method,
        referenceNo: r.reference_no || '',
        cashReceived: Number(r.cash_received || 0),
        vdsWithheld: Number(r.vds_withheld || 0),
        aitWithheld: Number(r.ait_withheld || 0),
        grossSettled: Number(r.cash_received || 0) + Number(r.vds_withheld || 0) + Number(r.ait_withheld || 0),
        challanCertificateUrl: r.challan_certificate_url || '',
        notes: r.notes || '',
      })),
      tenders: tendersRes.rows.map((r) => ({
        id: r.id,
        tenderCode: r.tender_code,
        clientId: r.client_id,
        clientName: r.client_name || r.authority_name,
        authorityName: r.authority_name,
        title: r.title,
        tenderType: r.tender_type,
        estimatedValue: Number(r.estimated_value || 0),
        bidSecurityBdt: Number(r.bid_security_bdt || 0),
        submissionDeadline: r.submission_deadline,
        stage: r.stage,
        leadUserId: r.lead_user_id,
        leadUserName: r.lead_user_name || 'Unassigned',
        notes: r.notes || '',
      })),
      followups: followupsRes.rows.map((r) => ({
        id: r.id,
        clientId: r.client_id,
        clientName: r.client_name,
        channel: r.channel,
        summary: r.summary,
        nextFollowupDate: this.isoDate(r.next_followup_date),
        isCompleted: Boolean(r.is_completed),
        createdByName: r.created_by_name || 'Admin',
        createdAt: r.created_at,
      })),
    };
  }

  async updateClient(id: string, data: any) {
    const typeRaw = data.clientType ? String(data.clientType).toLowerCase() : null;
    const validType = typeRaw && ['government', 'private', 'ngo', 'international', 'other'].includes(typeRaw) ? typeRaw : null;
    const res = await this.db.query(
      `UPDATE clients
       SET name = COALESCE($1, name),
           client_type = COALESCE($2::client_type_enum, client_type),
           contact_person = COALESCE($3, contact_person),
           email = COALESCE($4, email),
           phone = COALESCE($5, phone),
           bin_number = COALESCE($6, bin_number),
           tin_number = COALESCE($7, tin_number),
           status = COALESCE($8, status),
           responsible_user_id = COALESCE($9, responsible_user_id),
           address = COALESCE($10, address),
           notes = COALESCE($11, notes),
           updated_at = NOW()
       WHERE id = $12 RETURNING *`,
      [
        data.name ?? null,
        validType,
        data.contactPerson ?? null,
        data.email ?? null,
        data.phone ?? null,
        data.binNumber ?? null,
        data.tinNumber ?? null,
        data.status ?? null,
        data.responsibleUserId ?? null,
        data.address ?? null,
        data.notes ?? null,
        id,
      ],
    );
    return res.rows[0];
  }

  async createContract(data: any) {
    const code = data.contractCode || `CNT-2026-${String(Date.now()).slice(-3)}`;
    const res = await this.db.query(
      `INSERT INTO client_contracts
       (contract_code, client_id, project_id, title, contract_value, variation_value, vat_rate, vat_included, signed_date, start_date, expiry_date, retention_pct, status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
      [
        code,
        data.clientId,
        data.projectId || null,
        data.title,
        Number(data.contractValue || 0),
        Number(data.variationValue || 0),
        Number(data.vatRate ?? 15),
        Boolean(data.vatIncluded),
        data.signedDate || null,
        data.startDate || null,
        data.expiryDate || null,
        Number(data.retentionPct ?? 5),
        data.status || 'active',
      ],
    );
    return res.rows[0];
  }

  async createInvoice(data: any, user: any) {
    const invNo = data.invoiceNumber || `INV-2026-${String(Date.now()).slice(-4)}`;
    const base = Number(data.baseAmount || 0);
    const vat = Number(data.vatAmount || 0);
    const total = Number(data.totalAmount || base + vat);
    const res = await this.db.query(
      `INSERT INTO client_invoices
       (invoice_number, client_id, contract_id, project_id, milestone_label, issue_date, due_date, base_amount, vat_amount, total_amount, status, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) RETURNING *`,
      [
        invNo,
        data.clientId,
        data.contractId || null,
        data.projectId || null,
        data.milestoneLabel || 'Milestone Billing',
        data.issueDate || new Date().toISOString().slice(0, 10),
        data.dueDate || new Date().toISOString().slice(0, 10),
        base,
        vat,
        total,
        data.status || 'sent',
        user.id,
      ],
    );
    return res.rows[0];
  }

  async recordClientPayment(data: any, user: any) {
    const invRes = await this.db.query(`SELECT * FROM client_invoices WHERE id = $1`, [data.invoiceId]);
    const inv = invRes.rows[0];
    if (!inv) throw new NotFoundException('Invoice not found');

    const cash = Number(data.cashReceived || 0);
    const vds = Number(data.vdsWithheld || 0);
    const ait = Number(data.aitWithheld || 0);
    const grossSettled = cash + vds + ait;
    const rcpt = data.receiptNumber || `RCPT-2026-${String(Date.now()).slice(-4)}`;

    const payRes = await this.db.query(
      `INSERT INTO client_payments
       (receipt_number, invoice_id, client_id, payment_date, payment_method, reference_no, cash_received, vds_withheld, ait_withheld, notes, recorded_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING *`,
      [
        rcpt,
        data.invoiceId,
        inv.client_id,
        data.paymentDate || new Date().toISOString().slice(0, 10),
        data.paymentMethod || 'BEFTN / Bank Transfer',
        data.referenceNo || '',
        cash,
        vds,
        ait,
        data.notes || '',
        user.id,
      ],
    );

    const newReceived = Number(inv.received_amount || 0) + grossSettled;
    const total = Number(inv.total_amount || 0);
    const nextStatus = newReceived >= total - 0.5 ? 'paid' : 'partial';
    await this.db.query(
      `UPDATE client_invoices
       SET received_amount = $1,
           vds_deducted = COALESCE(vds_deducted, 0) + $2,
           ait_deducted = COALESCE(ait_deducted, 0) + $3,
           status = $4
       WHERE id = $5`,
      [newReceived, vds, ait, nextStatus, inv.id],
    );
    return payRes.rows[0];
  }

  async createTender(data: any) {
    const code = data.tenderCode || `TND-2026-${String(Date.now()).slice(-3)}`;
    const res = await this.db.query(
      `INSERT INTO client_tenders
       (tender_code, client_id, authority_name, title, tender_type, estimated_value, bid_security_bdt, submission_deadline, stage, lead_user_id, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING *`,
      [
        code,
        data.clientId || null,
        data.authorityName,
        data.title,
        data.tenderType || 'RFP',
        Number(data.estimatedValue || 0),
        Number(data.bidSecurityBdt || 0),
        data.submissionDeadline,
        data.stage || 'preparing',
        data.leadUserId || null,
        data.notes || '',
      ],
    );
    return res.rows[0];
  }

  async createFollowup(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO crm_followups (client_id, channel, summary, next_followup_date, created_by)
       VALUES ($1,$2,$3,$4,$5) RETURNING *`,
      [data.clientId, data.channel || 'Call', data.summary, data.nextFollowupDate || null, user.id],
    );
    return res.rows[0];
  }

  // =========================================================================
  // 5. CENTRAL MULTI-STAGE APPROVALS & RULES (Slide A38)
  // =========================================================================
  async getCentralApprovals() {
    const [expRes, leaveRes, advRes, tsRes, eqRes, rulesRes, logsRes] = await Promise.all([
      this.db.query(
        `SELECT e.id, e.voucher_no, e.employee_id, u.full_name AS requester_name, u.department, u.employee_code,
                p.project_code, p.name AS project_name, c.name AS category_name,
                e.amount, e.vat_amount, e.note, e.date, e.status::text AS status, e.payment_status,
                e.receipt_photo_url, e.receipt_photo_urls, e.rejection_reason, e.created_at
         FROM expenses e
         JOIN users u ON u.id = e.employee_id
         LEFT JOIN projects p ON p.id = e.project_id
         LEFT JOIN categories c ON c.id = e.category_id
         ORDER BY e.created_at DESC`,
      ),
      this.db.query(
        `SELECT lr.id, lr.user_id, u.full_name AS requester_name, u.department, u.employee_code,
                lr.leave_type::text AS leave_type, lr.start_date, lr.end_date, lr.reason,
                lr.status::text AS status, lr.created_at
         FROM leave_records lr
         JOIN users u ON u.id = lr.user_id
         ORDER BY lr.created_at DESC`,
      ),
      this.db.query(
        `SELECT ea.id, ea.user_id, u.full_name AS requester_name, u.department, u.employee_code,
                p.project_code, p.name AS project_name,
                ea.amount, ea.outstanding_amount, ea.purpose, ea.status, ea.due_date, ea.documents, ea.requested_at
         FROM employee_advances ea
         JOIN users u ON u.id = ea.user_id
         LEFT JOIN projects p ON p.id = ea.project_id
         ORDER BY ea.requested_at DESC`,
      ),
      this.db.query(
        `SELECT ht.id, ht.user_id, u.full_name AS requester_name, u.department, u.employee_code,
                ht.work_date, ht.hours, ht.work_summary, ht.status, ht.review_note, ht.created_at
         FROM hr_timesheets ht
         JOIN users u ON u.id = ht.user_id
         ORDER BY ht.work_date DESC LIMIT 30`,
      ),
      this.db.query(
        `SELECT em.id, em.asset_id, ea.asset_code, ea.name AS asset_name,
                em.maintenance_type, em.cost_bdt, em.status, em.description, em.service_date,
                em.reported_by, u.full_name AS requester_name, u.department, u.employee_code, em.created_at
         FROM equipment_maintenance em
         JOIN equipment_assets ea ON ea.id = em.asset_id
         LEFT JOIN users u ON u.id = em.reported_by
         ORDER BY em.created_at DESC`,
      ),
      this.db.query(`SELECT * FROM approval_rules ORDER BY module_key ASC, min_amount ASC`),
      this.db.query(
        `SELECT aal.*, u1.full_name AS actor_name, u2.full_name AS delegated_to_name
         FROM approval_actions_log aal
         LEFT JOIN users u1 ON u1.id = aal.actor_id
         LEFT JOIN users u2 ON u2.id = aal.delegated_to
         ORDER BY aal.created_at DESC LIMIT 100`,
      ),
    ]);

    const logByEntity = new Map<string, any[]>();
    for (const l of logsRes.rows) {
      const key = `${l.module_key}:${l.entity_id}`;
      const arr = logByEntity.get(key) || [];
      arr.push({
        id: l.id,
        stageNumber: l.stage_number,
        action: l.action,
        actorName: l.actor_name || 'Approver',
        delegatedToName: l.delegated_to_name || null,
        isEmergency: Boolean(l.is_emergency),
        remarks: l.remarks || '',
        createdAt: l.created_at,
      });
      logByEntity.set(key, arr);
    }

    const mapEffectiveStatus = (raw: string, history: any[]) => {
      const latest = history[0];
      if (raw === 'pending' && latest?.action === 'return_for_correction') return 'returned';
      return raw;
    };

    const items = [
      ...expRes.rows.map((e) => {
        const hist = logByEntity.get(`expense:${e.id}`) || [];
        const amt = Number(e.amount || 0);
        const stages =
          amt > 25000
            ? ['Project Manager', 'Head of Finance', 'Managing Director / Admin']
            : amt > 5000
            ? ['Project Manager', 'Head of Finance']
            : ['Project Manager', 'Finance Verification'];
        return {
          id: e.id,
          moduleKey: 'expense',
          categoryLabel: 'Expenditure',
          refCode: e.voucher_no || `EXP-${String(e.id).slice(0, 6).toUpperCase()}`,
          requesterId: e.employee_id,
          requesterName: e.requester_name,
          requesterCode: e.employee_code || '',
          department: e.department || 'Operations',
          projectLabel: e.project_code ? `${e.project_code} — ${e.project_name}` : 'Office Overhead',
          title: `${e.category_name || 'Expense'}: ${e.note || 'Voucher Claim'}`,
          amountBdt: amt,
          metricLabel: `৳${amt.toLocaleString('en-IN')}`,
          submittedDate: this.isoDate(e.date) || this.isoDate(e.created_at),
          status: mapEffectiveStatus(e.status, hist),
          paymentStatus: e.payment_status || 'unpaid',
          isEmergency: hist.some((h) => h.isEmergency),
          isDelegated: hist.some((h) => h.action === 'delegate'),
          delegatedToName: hist.find((h) => h.delegatedToName)?.delegatedToName || null,
          stages,
          evidenceUrls: [e.receipt_photo_url, ...(Array.isArray(e.receipt_photo_urls) ? e.receipt_photo_urls : [])].filter(Boolean),
          history: hist,
        };
      }),
      ...leaveRes.rows.map((l) => {
        const hist = logByEntity.get(`leave:${l.id}`) || [];
        const s = this.isoDate(l.start_date);
        const e = this.isoDate(l.end_date);
        return {
          id: l.id,
          moduleKey: 'leave',
          categoryLabel: 'Leave',
          refCode: `LV-${String(l.id).slice(0, 6).toUpperCase()}`,
          requesterId: l.user_id,
          requesterName: l.requester_name,
          requesterCode: l.employee_code || '',
          department: l.department || 'Operations',
          projectLabel: 'HR Entitlement',
          title: `${String(l.leave_type).toUpperCase()} Leave (${s} to ${e}) — ${l.reason || ''}`,
          amountBdt: 0,
          metricLabel: `${s} → ${e}`,
          submittedDate: this.isoDate(l.created_at),
          status: mapEffectiveStatus(l.status, hist),
          paymentStatus: 'n/a',
          isEmergency: l.leave_type === 'emergency' || hist.some((h) => h.isEmergency),
          isDelegated: hist.some((h) => h.action === 'delegate'),
          delegatedToName: hist.find((h) => h.delegatedToName)?.delegatedToName || null,
          stages: ['Supervisor', 'HR / Admin Confirmation'],
          evidenceUrls: [],
          history: hist,
        };
      }),
      ...advRes.rows.map((a) => {
        const hist = logByEntity.get(`advance:${a.id}`) || [];
        const amt = Number(a.amount || 0);
        return {
          id: a.id,
          moduleKey: 'advance',
          categoryLabel: 'Employee Advances',
          refCode: `ADV-${String(a.id).slice(0, 6).toUpperCase()}`,
          requesterId: a.user_id,
          requesterName: a.requester_name,
          requesterCode: a.employee_code || '',
          department: a.department || 'Operations',
          projectLabel: a.project_code ? `${a.project_code} — ${a.project_name}` : 'Corporate Advance',
          title: a.purpose || 'Field Mobilization Advance',
          amountBdt: amt,
          metricLabel: `৳${amt.toLocaleString('en-IN')}`,
          submittedDate: this.isoDate(a.requested_at),
          status: mapEffectiveStatus(a.status === 'settled' ? 'approved' : a.status, hist),
          paymentStatus: a.status === 'settled' ? 'settled' : a.status === 'approved' ? 'disbursed' : 'unpaid',
          isEmergency: hist.some((h) => h.isEmergency),
          isDelegated: hist.some((h) => h.action === 'delegate'),
          delegatedToName: hist.find((h) => h.delegatedToName)?.delegatedToName || null,
          stages: ['Project / Dept Lead', 'Admin & Finance Authorization'],
          evidenceUrls: [],
          history: hist,
        };
      }),
      ...tsRes.rows.map((t) => {
        const hist = logByEntity.get(`timesheet:${t.id}`) || [];
        return {
          id: t.id,
          moduleKey: 'timesheet',
          categoryLabel: 'Attendance',
          refCode: `TS-${String(t.id).slice(0, 6).toUpperCase()}`,
          requesterId: t.user_id,
          requesterName: t.requester_name,
          requesterCode: t.employee_code || '',
          department: t.department || 'Operations',
          projectLabel: 'Attendance & Timesheet',
          title: `${this.isoDate(t.work_date)} Session (${t.hours}h) — ${t.work_summary || 'Daily work log'}`,
          amountBdt: 0,
          metricLabel: `${t.hours} hrs`,
          submittedDate: this.isoDate(t.work_date),
          status: mapEffectiveStatus(t.status === 'submitted' ? 'pending' : t.status, hist),
          paymentStatus: 'payroll_linked',
          isEmergency: hist.some((h) => h.isEmergency),
          isDelegated: hist.some((h) => h.action === 'delegate'),
          delegatedToName: hist.find((h) => h.delegatedToName)?.delegatedToName || null,
          stages: ['Project Manager Review', 'Payroll Lock'],
          evidenceUrls: [],
          history: hist,
        };
      }),
      ...eqRes.rows.map((m) => {
        const hist = logByEntity.get(`equipment:${m.id}`) || [];
        const cost = Number(m.cost_bdt || 0);
        const mappedStatus = m.status === 'completed' ? 'approved' : m.status === 'rejected' ? 'rejected' : 'pending';
        return {
          id: m.id,
          moduleKey: 'equipment',
          categoryLabel: 'Equipment',
          refCode: m.asset_code,
          requesterId: m.reported_by,
          requesterName: m.requester_name || 'Survey Store',
          requesterCode: m.employee_code || '',
          department: m.department || 'Surveying',
          projectLabel: `${m.asset_code} — ${m.asset_name}`,
          title: `${String(m.maintenance_type).replace('_', ' ').toUpperCase()}: ${m.description}`,
          amountBdt: cost,
          metricLabel: `৳${cost.toLocaleString('en-IN')}`,
          submittedDate: this.isoDate(m.service_date),
          status: mapEffectiveStatus(mappedStatus, hist),
          paymentStatus: 'unpaid',
          isEmergency: m.maintenance_type === 'damage_report' || hist.some((h) => h.isEmergency),
          isDelegated: hist.some((h) => h.action === 'delegate'),
          delegatedToName: hist.find((h) => h.delegatedToName)?.delegatedToName || null,
          stages: ['Asset Custodian', 'Admin Authorization'],
          evidenceUrls: [],
          history: hist,
        };
      }),
    ];

    return {
      items,
      rules: rulesRes.rows.map((r) => ({
        id: r.id,
        moduleKey: r.module_key,
        ruleName: r.rule_name,
        minAmount: Number(r.min_amount || 0),
        maxAmount: r.max_amount !== null ? Number(r.max_amount) : null,
        requiredStages: Array.isArray(r.required_stages) ? r.required_stages : [],
        allowEmergencyBypass: Boolean(r.allow_emergency_bypass),
        isActive: Boolean(r.is_active),
      })),
    };
  }

  async executeApprovalDecision(body: any, user: any) {
    const { moduleKey, entityId, action, remarks, delegatedTo, isEmergency } = body;
    if (!moduleKey || !entityId || !action) {
      throw new BadRequestException('moduleKey, entityId, and action are required');
    }
    if (action === 'reject' && (!remarks || !String(remarks).trim())) {
      throw new BadRequestException('A rejection reason is mandatory');
    }

    // Anti-fraud self-approval check on expenses & advances
    if (action === 'approve') {
      if (moduleKey === 'expense') {
        const check = await this.db.query(`SELECT employee_id FROM expenses WHERE id = $1`, [entityId]);
        if (check.rows[0]?.employee_id === user.id) {
          throw new ForbiddenException('Anti-fraud rule: You cannot approve your own expense report');
        }
      } else if (moduleKey === 'advance') {
        const check = await this.db.query(`SELECT user_id FROM employee_advances WHERE id = $1`, [entityId]);
        if (check.rows[0]?.user_id === user.id && user.role !== 'main_admin') {
          throw new ForbiddenException('Anti-fraud rule: You cannot approve your own cash advance');
        }
      }
    }

    // Apply domain transition (note: Approval != Payment; payment_status stays unchanged!)
    if (action === 'approve' || action === 'reject') {
      const next = action === 'approve' ? 'approved' : 'rejected';
      if (moduleKey === 'expense') {
        await this.db.query(
          `UPDATE expenses SET status = $1::expense_status_enum, rejection_reason = CASE WHEN $1 = 'rejected' THEN $2 ELSE rejection_reason END, updated_at = NOW() WHERE id = $3`,
          [next, remarks || null, entityId],
        );
      } else if (moduleKey === 'leave') {
        await this.db.query(
          `UPDATE leave_records SET status = $1, is_approved = ($1 = 'approved'), approved_by = $2 WHERE id = $3`,
          [next, user.id, entityId],
        );
      } else if (moduleKey === 'advance') {
        await this.db.query(
          `UPDATE employee_advances SET status = $1, review_note = $2, reviewed_by = $3, reviewed_at = NOW() WHERE id = $4`,
          [next, remarks || null, user.id, entityId],
        );
      } else if (moduleKey === 'timesheet') {
        await this.db.query(
          `UPDATE hr_timesheets SET status = $1, review_note = $2, reviewed_by = $3, reviewed_at = NOW() WHERE id = $4`,
          [next === 'rejected' ? 'correction_required' : 'approved', remarks || null, user.id, entityId],
        );
      } else if (moduleKey === 'equipment') {
        await this.db.query(
          `UPDATE equipment_maintenance SET status = $1 WHERE id = $2`,
          [next === 'approved' ? 'completed' : 'scheduled', entityId],
        );
      }
    } else if (action === 'return_for_correction') {
      if (moduleKey === 'timesheet') {
        await this.db.query(`UPDATE hr_timesheets SET status = 'correction_required', review_note = $1 WHERE id = $2`, [remarks || '', entityId]);
      }
    }

    const logRes = await this.db.query(
      `INSERT INTO approval_actions_log (module_key, entity_id, stage_number, action, actor_id, delegated_to, is_emergency, remarks)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [moduleKey, entityId, 1, action, user.id, delegatedTo || null, Boolean(isEmergency || action === 'mark_emergency'), remarks || ''],
    );
    await this.logAudit(user.id, `approval_${action}`, moduleKey, entityId, { remarks, delegatedTo, isEmergency });
    return logRes.rows[0];
  }

  async saveApprovalRule(body: any) {
    if (body.id) {
      const res = await this.db.query(
        `UPDATE approval_rules
         SET rule_name = COALESCE($1, rule_name),
             min_amount = COALESCE($2, min_amount),
             max_amount = $3,
             allow_emergency_bypass = COALESCE($4, allow_emergency_bypass),
             is_active = COALESCE($5, is_active),
             updated_at = NOW()
         WHERE id = $6 RETURNING *`,
        [body.ruleName ?? null, body.minAmount ?? null, body.maxAmount ?? null, body.allowEmergencyBypass ?? null, body.isActive ?? null, body.id],
      );
      return res.rows[0];
    }
    const res = await this.db.query(
      `INSERT INTO approval_rules (module_key, rule_name, min_amount, max_amount, required_stages, allow_emergency_bypass)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [body.moduleKey || 'expense', body.ruleName, Number(body.minAmount || 0), body.maxAmount ?? null, JSON.stringify(body.requiredStages || []), Boolean(body.allowEmergencyBypass ?? true)],
    );
    return res.rows[0];
  }

  // =========================================================================
  // 6. EXPENSE PAYMENT RECORDING (F09 — Strict Approval != Payment)
  // =========================================================================
  async recordExpensePayment(expenseId: string, body: any, user: any) {
    const expRes = await this.db.query(`SELECT id, amount, status::text AS status, paid_amount FROM expenses WHERE id = $1`, [expenseId]);
    const exp = expRes.rows[0];
    if (!exp) throw new NotFoundException('Expense record not found');
    if (exp.status !== 'approved') {
      throw new ForbiddenException('Approval ≠ Payment rule: Only approved expenses can be disbursed or marked paid');
    }
    const total = Number(exp.amount || 0);
    const paidAmount = Number(body.paidAmount ?? total);
    const status = paidAmount <= 0 ? 'unpaid' : paidAmount >= total - 0.5 ? 'paid' : 'partial';
    const res = await this.db.query(
      `UPDATE expenses
       SET payment_status = $1, paid_amount = $2, payment_reference = $3,
           vendor_name = COALESCE($4, vendor_name),
           paid_at = CASE WHEN $1 IN ('partial','paid') THEN NOW() ELSE NULL END
       WHERE id = $5 RETURNING *`,
      [status, paidAmount, body.paymentReference || 'BANK-VOUCHER', body.vendorName ?? null, expenseId],
    );
    await this.logAudit(user.id, `expense_payment_${status}`, 'expense', expenseId, { paidAmount, paymentReference: body.paymentReference });
    return res.rows[0];
  }

  // =========================================================================
  // 7. VAT, TAX & AUDIT MANAGEMENT (Slide F15 — Reversal-Only Rule)
  // =========================================================================
  async getTaxCompliance(period?: string) {
    const params: any[] = [];
    const where = period && period !== 'all' ? `WHERE tt.tax_period = $1` : '';
    if (where) params.push(period);

    const [txRes, settingsRes, projVatRes] = await Promise.all([
      this.db.query(
        `SELECT tt.*, p.project_code, p.name AS project_name
         FROM tax_transactions tt
         LEFT JOIN projects p ON p.id = tt.project_id
         ${where}
         ORDER BY tt.challan_date DESC NULLS LAST, tt.created_at DESC`,
        params,
      ),
      this.db.query(`SELECT * FROM company_settings LIMIT 1`),
      this.db.query(
        `SELECT p.id, p.project_code, p.name, p.gross_project_value, p.tax_status::text AS tax_status, p.tax_rate,
                COALESCE(SUM(ci.vat_amount), 0) AS billed_output_vat,
                COALESCE(SUM(ci.vds_deducted), 0) AS client_vds_deducted,
                COALESCE((SELECT SUM(e.vat_amount) FROM expenses e WHERE e.project_id = p.id AND e.status = 'approved'), 0) AS project_input_vat
         FROM projects p
         LEFT JOIN client_invoices ci ON ci.project_id = p.id AND ci.status <> 'cancelled'
         GROUP BY p.id
         ORDER BY p.project_code ASC`,
      ),
    ]);

    const cs = settingsRes.rows[0] || {};
    return {
      settings: {
        standardVatRate: Number(cs.standard_vat_rate ?? 15),
        standardTdsRate: Number(cs.standard_tds_rate ?? 5),
        vatReturnDay: Number(cs.vat_return_day ?? 15),
        lockedPeriod: cs.locked_period || null,
      },
      transactions: txRes.rows.map((r) => ({
        id: r.id,
        taxPeriod: r.tax_period,
        taxCategory: r.tax_category,
        sourceModule: r.source_module,
        projectId: r.project_id,
        projectCode: r.project_code || '',
        projectName: r.project_name || 'Corporate / HQ',
        partyName: r.party_name || '',
        partyBinTin: r.party_bin_tin || '',
        taxableBase: Number(r.taxable_base || 0),
        taxRate: Number(r.tax_rate || 0),
        taxAmount: Number(r.tax_amount || 0),
        challanNo: r.challan_no || '',
        challanDate: this.isoDate(r.challan_date),
        challanUrl: r.challan_url || '',
        status: r.status,
        reversalOfId: r.reversal_of_id,
        notes: r.notes || '',
      })),
      projectVatSummary: projVatRes.rows.map((p) => ({
        projectId: p.id,
        projectCode: p.project_code,
        projectName: p.name,
        contractValue: Number(p.gross_project_value || 0),
        taxStatus: p.tax_status,
        taxRate: Number(p.tax_rate ?? 15),
        billedOutputVat: Number(p.billed_output_vat || 0),
        clientVdsDeducted: Number(p.client_vds_deducted || 0),
        projectInputVat: Number(p.project_input_vat || 0),
        netProjectVat: Number(p.billed_output_vat || 0) - Number(p.client_vds_deducted || 0) - Number(p.project_input_vat || 0),
      })),
    };
  }

  async createTaxTransaction(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO tax_transactions
       (tax_period, tax_category, source_module, project_id, party_name, party_bin_tin, taxable_base, tax_rate, tax_amount, challan_no, challan_date, challan_url, status, notes, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15) RETURNING *`,
      [
        data.taxPeriod || '2026-12',
        data.taxCategory || 'output_vat',
        data.sourceModule || 'manual',
        data.projectId || null,
        data.partyName || '',
        data.partyBinTin || '',
        Number(data.taxableBase || 0),
        Number(data.taxRate || 0),
        Number(data.taxAmount || 0),
        data.challanNo || '',
        data.challanDate || new Date().toISOString().slice(0, 10),
        data.challanUrl || null,
        data.status || 'recorded',
        data.notes || '',
        user.id,
      ],
    );
    return res.rows[0];
  }

  async reverseTaxTransaction(id: string, reason: string, user: any) {
    const origRes = await this.db.query(`SELECT * FROM tax_transactions WHERE id = $1`, [id]);
    const orig = origRes.rows[0];
    if (!orig) throw new NotFoundException('Tax transaction not found');
    if (orig.status === 'reversed') throw new BadRequestException('Transaction is already reversed');

    await this.db.query(`UPDATE tax_transactions SET status = 'reversed' WHERE id = $1`, [id]);
    const revRes = await this.db.query(
      `INSERT INTO tax_transactions
       (tax_period, tax_category, source_module, project_id, party_name, party_bin_tin, taxable_base, tax_rate, tax_amount, challan_no, challan_date, status, reversal_of_id, notes, created_by)
       VALUES ($1,$2,'reversal',$3,$4,$5,$6,$7,$8,$9,CURRENT_DATE,'recorded',$10,$11,$12) RETURNING *`,
      [
        orig.tax_period,
        orig.tax_category,
        orig.project_id,
        orig.party_name,
        orig.party_bin_tin,
        -Number(orig.taxable_base || 0),
        Number(orig.tax_rate || 0),
        -Number(orig.tax_amount || 0),
        `REV-${orig.challan_no || String(orig.id).slice(0, 6)}`,
        orig.id,
        `Reversal entry: ${reason || 'Audit adjustment'}`,
        user.id,
      ],
    );
    await this.logAudit(user.id, 'tax_transaction_reversed', 'tax_transaction', id, { reason, reversalId: revRes.rows[0].id });
    return revRes.rows[0];
  }

  // =========================================================================
  // 8. CHAT GROUPS, ANNOUNCEMENTS, CALENDAR, REPORTS HUB & COMPANY SETTINGS
  // =========================================================================
  async createCustomChatGroup(data: any, user: any) {
    if (!data.name) throw new BadRequestException('Group name is required');
    const category = data.groupCategory || 'temporary'; // 'department' | 'project' | 'temporary'
    const isOfficial = category !== 'temporary';
    const chRes = await this.db.query(
      `INSERT INTO chat_channels (type, name, project_id, created_by, group_category, department_name, is_official, is_archived)
       VALUES ('group', $1, $2, $3, $4, $5, $6, FALSE) RETURNING *`,
      [data.name, data.projectId || null, user.id, category, data.departmentName || null, isOfficial],
    );
    const channel = chRes.rows[0];
    const memberIds = Array.from(new Set([user.id, ...(Array.isArray(data.memberIds) ? data.memberIds : [])]));
    for (const uid of memberIds) {
      await this.db.query(
        `INSERT INTO chat_participants (channel_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`,
        [channel.id, uid],
      );
    }
    await this.logAudit(user.id, 'chat_group_created', 'chat_channel', channel.id, { name: data.name, category });
    return channel;
  }

  async getChatChannelMetadata() {
    const res = await this.db.query(
      `SELECT cc.id, cc.type, cc.name, cc.project_id, cc.group_category, cc.department_name, cc.is_official, cc.is_archived,
              (SELECT COUNT(*) FROM chat_participants cp WHERE cp.channel_id = cc.id) AS member_count,
              (SELECT COUNT(*) FROM chat_messages cm WHERE cm.channel_id = cc.id AND (cm.file_url IS NOT NULL OR cm.image_url IS NOT NULL)) AS files_count
       FROM chat_channels cc`,
    );
    return res.rows.map((r) => ({
      id: r.id,
      type: r.type,
      name: r.name,
      projectId: r.project_id,
      groupCategory: r.type === 'direct' ? 'direct' : (r.group_category || (r.project_id ? 'project' : 'official')),
      departmentName: r.department_name || '',
      isOfficial: Boolean(r.is_official),
      isArchived: Boolean(r.is_archived),
      memberCount: Number(r.member_count || 0),
      filesCount: Number(r.files_count || 0),
    }));
  }

  async updateChatChannelMeta(id: string, body: any, user: any) {
    if (body.addMemberId) {
      await this.db.query(
        `INSERT INTO chat_participants (channel_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`,
        [id, body.addMemberId],
      );
      await this.logAudit(user.id, 'chat_member_added', 'chat_channel', id, { memberId: body.addMemberId });
    }
    const res = await this.db.query(
      `UPDATE chat_channels
       SET is_official = COALESCE($1, is_official),
           group_category = CASE WHEN $1 = TRUE AND group_category = 'temporary' THEN 'department' ELSE COALESCE($2, group_category) END,
           is_archived = COALESCE($3, is_archived),
           updated_at = NOW()
       WHERE id = $4 RETURNING *`,
      [body.isOfficial ?? null, body.groupCategory ?? null, body.isArchived ?? null, id],
    );
    if (body.isOfficial) {
      await this.logAudit(user.id, 'chat_converted_to_official', 'chat_channel', id, {});
    }
    return res.rows[0];
  }

  async getCommunicationsHub() {
    const [annRes, calRes, holRes] = await Promise.all([
      this.db.query(
        `SELECT a.*, u.full_name AS published_by_name, p.project_code, p.name AS project_name
         FROM announcements a
         LEFT JOIN users u ON u.id = a.published_by
         LEFT JOIN projects p ON p.id = a.target_project_id
         ORDER BY a.is_pinned DESC, a.created_at DESC`,
      ),
      this.db.query(
        `SELECT ce.*, p.project_code, p.name AS project_name, u.full_name AS created_by_name
         FROM calendar_events ce
         LEFT JOIN projects p ON p.id = ce.project_id
         LEFT JOIN users u ON u.id = ce.created_by
         ORDER BY ce.start_at ASC`,
      ),
      this.db.query(`SELECT * FROM holidays ORDER BY date ASC`),
    ]);

    return {
      announcements: annRes.rows.map((a) => ({
        id: a.id,
        title: a.title,
        body: a.body,
        category: a.category,
        audienceScope: a.audience_scope,
        targetDepartment: a.target_department || '',
        targetProjectCode: a.project_code || '',
        eventDate: this.isoDate(a.event_date),
        isPinned: Boolean(a.is_pinned),
        attachmentUrl: a.attachment_url || '',
        publishedByName: a.published_by_name || 'Management',
        createdAt: a.created_at,
      })),
      calendarEvents: calRes.rows.map((e) => ({
        id: e.id,
        title: e.title,
        eventType: e.event_type,
        startAt: e.start_at,
        endAt: e.end_at,
        location: e.location || 'Banani HQ',
        projectId: e.project_id,
        projectCode: e.project_code || '',
        description: e.description || '',
        createdByName: e.created_by_name || 'Admin',
      })),
      holidays: holRes.rows.map((h) => ({
        id: h.id,
        name: h.name,
        date: this.isoDate(h.date),
        isRecurring: Boolean(h.is_recurring),
      })),
    };
  }

  async createAnnouncement(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO announcements
       (title, body, category, audience_scope, target_department, target_project_id, event_date, is_pinned, attachment_url, published_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
      [
        data.title,
        data.body,
        data.category || 'Management Notice',
        data.audienceScope || 'all',
        data.targetDepartment || null,
        data.targetProjectId || null,
        data.eventDate || null,
        Boolean(data.isPinned),
        data.attachmentUrl || null,
        user.id,
      ],
    );
    return res.rows[0];
  }

  async deleteAnnouncement(id: string) {
    await this.db.query(`DELETE FROM announcements WHERE id = $1`, [id]);
    return { success: true };
  }

  async createCalendarEvent(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO calendar_events (title, event_type, start_at, end_at, location, project_id, description, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [
        data.title,
        data.eventType || 'Meeting',
        data.startAt,
        data.endAt || null,
        data.location || 'Banani HQ',
        data.projectId || null,
        data.description || '',
        user.id,
      ],
    );
    return res.rows[0];
  }

  async deleteCalendarEvent(id: string) {
    await this.db.query(`DELETE FROM calendar_events WHERE id = $1`, [id]);
    return { success: true };
  }

  async getReportsHub() {
    const [schedRes, docsRes, challansRes, expReceiptsRes] = await Promise.all([
      this.db.query(`SELECT * FROM report_schedules ORDER BY created_at DESC`),
      this.db.query(
        `SELECT pd.id, pd.document_name AS title, pd.folder_category AS doc_type, pd.version_label, pd.file_url, pd.status, pd.created_at, p.project_code
         FROM project_documents pd JOIN projects p ON p.id = pd.project_id ORDER BY pd.created_at DESC`,
      ),
      this.db.query(
        `SELECT tt.id, COALESCE(tt.challan_no, 'Tax Record') AS title, tt.tax_category AS doc_type, tt.challan_url AS file_url, tt.status, tt.challan_date AS created_at, tt.party_name
         FROM tax_transactions tt WHERE tt.challan_no IS NOT NULL ORDER BY tt.created_at DESC`,
      ),
      this.db.query(
        `SELECT e.id, COALESCE(e.voucher_no, 'Expense Voucher') AS title, COALESCE(c.name, 'Expense') AS doc_type, e.receipt_photo_url AS file_url, e.status::text AS status, e.date AS created_at, p.project_code
         FROM expenses e LEFT JOIN categories c ON c.id = e.category_id LEFT JOIN projects p ON p.id = e.project_id
         ORDER BY e.date DESC LIMIT 30`,
      ),
    ]);

    return {
      schedules: schedRes.rows.map((s) => ({
        id: s.id,
        reportCategory: s.report_category,
        reportName: s.report_name,
        frequency: s.frequency,
        exportFormat: s.export_format,
        recipientEmails: Array.isArray(s.recipient_emails) ? s.recipient_emails : [],
        isActive: Boolean(s.is_active),
        lastRunAt: s.last_run_at,
        nextRunAt: s.next_run_at,
      })),
      documentRecords: [
        ...docsRes.rows.map((d) => ({
          id: d.id,
          sourceModule: 'Project Repository',
          code: d.project_code,
          title: `${d.title} (${d.version_label})`,
          docType: d.doc_type,
          status: d.status,
          date: this.isoDate(d.created_at),
          fileUrl: d.file_url || '',
        })),
        ...challansRes.rows.map((c) => ({
          id: c.id,
          sourceModule: 'VAT & Tax Challans',
          code: c.doc_type,
          title: `${c.title} — ${c.party_name || 'NBR'}`,
          docType: String(c.doc_type).toUpperCase(),
          status: c.status,
          date: this.isoDate(c.created_at),
          fileUrl: c.file_url || '',
        })),
        ...expReceiptsRes.rows.map((e) => ({
          id: e.id,
          sourceModule: 'Expense Vouchers',
          code: e.project_code || 'HQ-OFFICE',
          title: e.title,
          docType: e.doc_type,
          status: e.status,
          date: this.isoDate(e.created_at),
          fileUrl: e.file_url || '',
        })),
      ],
    };
  }

  async createReportSchedule(data: any, user: any) {
    const res = await this.db.query(
      `INSERT INTO report_schedules (report_category, report_name, frequency, export_format, recipient_emails, is_active, next_run_at, created_by)
       VALUES ($1,$2,$3,$4,$5,TRUE,NOW() + INTERVAL '7 days',$6) RETURNING *`,
      [
        data.reportCategory,
        data.reportName,
        data.frequency || 'monthly',
        data.exportFormat || 'XLSX',
        Array.isArray(data.recipientEmails) ? data.recipientEmails : [user.email || 'admin@gw.com'],
        user.id,
      ],
    );
    return res.rows[0];
  }

  async toggleReportSchedule(id: string, isActive: boolean) {
    const res = await this.db.query(`UPDATE report_schedules SET is_active = $1 WHERE id = $2 RETURNING *`, [isActive, id]);
    return res.rows[0];
  }

  async getCompanySettings() {
    const res = await this.db.query(`SELECT * FROM company_settings LIMIT 1`);
    const r = res.rows[0] || {};
    return {
      id: r.id,
      companyName: r.company_name || 'Geospatial Works Ltd.',
      baseCurrency: r.base_currency || 'BDT',
      dailyFoodAllowance: Number(r.daily_food_allowance ?? 800),
      defaultOfficeBenefitRate: Number(r.default_office_benefit_rate ?? 10),
      targetProfitMargin: Number(r.target_profit_margin ?? 25),
      standardVatRate: Number(r.standard_vat_rate ?? 15),
      standardTdsRate: Number(r.standard_tds_rate ?? 5),
      vatReturnDay: Number(r.vat_return_day ?? 15),
      lockedPeriod: r.locked_period || null,
    };
  }

  async updateCompanySettings(data: any, user: any) {
    const existing = await this.db.query(`SELECT id FROM company_settings LIMIT 1`);
    if (existing.rows[0]) {
      await this.db.query(
        `UPDATE company_settings
         SET company_name = COALESCE($1, company_name),
             daily_food_allowance = COALESCE($2, daily_food_allowance),
             standard_vat_rate = COALESCE($3, standard_vat_rate),
             standard_tds_rate = COALESCE($4, standard_tds_rate),
             vat_return_day = COALESCE($5, vat_return_day),
             locked_period = COALESCE($6, locked_period),
             updated_at = NOW()
         WHERE id = $7`,
        [
          data.companyName ?? null,
          data.dailyFoodAllowance ?? null,
          data.standardVatRate ?? null,
          data.standardTdsRate ?? null,
          data.vatReturnDay ?? null,
          data.lockedPeriod ?? null,
          existing.rows[0].id,
        ],
      );
      await this.logAudit(user.id, 'company_settings_updated', 'company_settings', existing.rows[0].id, data);
    }
    return this.getCompanySettings();
  }

  async getExecutiveDashboard() {
    const [invRes, cntRes, eqRes, taxRes, pendRes] = await Promise.all([
      this.db.query(
        `SELECT ci.id, ci.invoice_number, ci.total_amount, ci.received_amount, ci.due_date, ci.status, c.name AS client_name
         FROM client_invoices ci JOIN clients c ON c.id = ci.client_id WHERE ci.status <> 'cancelled' ORDER BY ci.due_date ASC`,
      ),
      this.db.query(
        `SELECT cc.id, cc.contract_code, cc.title, cc.expiry_date, cc.contract_value, c.name AS client_name
         FROM client_contracts cc JOIN clients c ON c.id = cc.client_id WHERE cc.status = 'active' ORDER BY cc.expiry_date ASC`,
      ),
      this.db.query(
        `SELECT ea.id, ea.asset_code, ea.name, ea.category, ea.status, ea.next_service_due, u.full_name AS custodian_name, p.project_code
         FROM equipment_assets ea LEFT JOIN users u ON u.id = ea.assigned_user_id LEFT JOIN projects p ON p.id = ea.assigned_project_id
         ORDER BY ea.asset_code ASC`,
      ),
      this.db.query(
        `SELECT tax_category, SUM(tax_amount) AS total FROM tax_transactions WHERE tax_period = '2026-12' AND status <> 'reversed' GROUP BY tax_category`,
      ),
      this.db.query(
        `SELECT
          (SELECT COUNT(*) FROM expenses WHERE status = 'pending') AS pending_expenses,
          (SELECT COUNT(*) FROM leave_records WHERE status = 'pending') AS pending_leaves,
          (SELECT COUNT(*) FROM employee_advances WHERE status = 'pending') AS pending_advances,
          (SELECT COUNT(*) FROM hr_timesheets WHERE status IN ('submitted','pending','correction_required')) AS pending_timesheets`,
      ),
    ]);

    const totalReceivables = invRes.rows.reduce(
      (sum, r) => sum + Math.max(0, Number(r.total_amount || 0) - Number(r.received_amount || 0)),
      0,
    );
    const totalCollected = invRes.rows.reduce((sum, r) => sum + Number(r.received_amount || 0), 0);
    const overdueInvoices = invRes.rows
      .filter((r) => r.status === 'overdue' || (Number(r.total_amount) > Number(r.received_amount) && new Date(r.due_date) < new Date()))
      .map((r) => ({
        id: r.id,
        invoiceNumber: r.invoice_number,
        clientName: r.client_name,
        dueDate: this.isoDate(r.due_date),
        amountDue: Math.max(0, Number(r.total_amount || 0) - Number(r.received_amount || 0)),
      }));

    const taxMap: Record<string, number> = {};
    for (const r of taxRes.rows) taxMap[r.tax_category] = Number(r.total || 0);
    const p = pendRes.rows[0] || {};
    const totalPendingApprovals =
      Number(p.pending_expenses || 0) +
      Number(p.pending_leaves || 0) +
      Number(p.pending_advances || 0) +
      Number(p.pending_timesheets || 0);

    return {
      totalReceivables,
      totalCollected,
      totalPendingApprovals,
      pendingBreakdown: {
        expenses: Number(p.pending_expenses || 0),
        leaves: Number(p.pending_leaves || 0),
        advances: Number(p.pending_advances || 0),
        timesheets: Number(p.pending_timesheets || 0),
      },
      overdueInvoices,
      expiringContracts: cntRes.rows.map((c) => ({
        id: c.id,
        contractCode: c.contract_code,
        title: c.title,
        clientName: c.client_name,
        expiryDate: this.isoDate(c.expiry_date),
        contractValue: Number(c.contract_value || 0),
      })),
      equipmentSummary: eqRes.rows.map((e) => ({
        id: e.id,
        assetCode: e.asset_code,
        name: e.name,
        category: e.category,
        status: e.status,
        nextServiceDue: this.isoDate(e.next_service_due),
        custodianName: e.custodian_name || 'HQ Store',
        projectCode: e.project_code || 'HQ',
      })),
      vatSnapshot: {
        outputVat: taxMap.output_vat || 0,
        inputVat: taxMap.input_vat || 0,
        clientVds: taxMap.client_vds || 0,
        netVatPayable: Math.max(0, (taxMap.output_vat || 0) - (taxMap.input_vat || 0) - (taxMap.client_vds || 0)),
        nextFilingDeadline: '2027-01-15',
      },
    };
  }

  async getSurveyLogs() {
    const [logsRes, eqUsageRes] = await Promise.all([
      this.db.query(
        `SELECT s.*,
                p.project_code,
                p.name AS project_name,
                u.full_name AS lead_name,
                u.employee_code AS lead_emp_code,
                u.designation AS lead_designation,
                u.department AS lead_department,
                u.avatar_url AS lead_avatar_url
         FROM survey_activity_logs s
         LEFT JOIN projects p ON p.id = s.project_id
         LEFT JOIN users u ON u.id = s.lead_user_id
         ORDER BY s.visit_date DESC, s.created_at DESC`,
      ),
      this.db.query(
        `SELECT l.id, l.usage_days, l.condition_out, l.condition_in, l.checkout_at,
                a.asset_code, a.name AS asset_name,
                u.full_name AS employee_name,
                p.project_code, p.name AS project_name
         FROM equipment_usage_logs l
         LEFT JOIN equipment_assets a ON a.id = l.asset_id
         LEFT JOIN users u ON u.id = l.user_id
         LEFT JOIN projects p ON p.id = l.project_id
         ORDER BY l.checkout_at DESC
         LIMIT 20`,
      ),
    ]);

    return {
      logs: logsRes.rows.map((r) => ({
        id: r.id,
        logCode: r.log_code,
        projectId: r.project_id,
        projectCode: r.project_code || '—',
        projectName: r.project_name || 'Unassigned Project',
        leadUserId: r.lead_user_id,
        leadName: r.lead_name || r.assigned_employees,
        leadEmpCode: r.lead_emp_code || '—',
        leadDesignation: r.lead_designation || 'Field Surveyor',
        leadDepartment: r.lead_department || 'Surveying',
        leadAvatarUrl: r.lead_avatar_url || '',
        assignedEmployees: r.assigned_employees,
        visitDate: this.isoDate(r.visit_date),
        location: r.location,
        objective: r.objective,
        surveyCost: Number(r.survey_cost || 0),
        equipmentSummary: r.equipment_summary || '—',
        status: r.status,
        documentsCount: Number(r.documents_count || 0),
        photosCount: Number(r.photos_count || 0),
        progressPct: Number(r.progress_pct || 0),
        activityTimeline: Array.isArray(r.activity_timeline) ? r.activity_timeline : [],
      })),
      equipmentAssignments: eqUsageRes.rows.map((e) => ({
        id: e.id,
        assetCode: e.asset_code,
        assetName: e.asset_name,
        employeeName: e.employee_name || '—',
        projectCode: e.project_code || 'HQ',
        projectName: e.project_name || 'HQ',
        issueDate: this.isoDate(e.checkout_at),
        usageDays: Number(e.usage_days || 0),
        condition: e.condition_in || e.condition_out || 'Good',
      })),
    };
  }

  async createSurveyLog(body: any, user: any) {
    const cntRes = await this.db.query(`SELECT COUNT(*) FROM survey_activity_logs`);
    const nextNum = parseInt(cntRes.rows[0]?.count || '0', 10) + 1;
    const code = `SL-${String(nextNum).padStart(3, '0')}`;
    const res = await this.db.query(
      `INSERT INTO survey_activity_logs
       (log_code, project_id, lead_user_id, assigned_employees, visit_date, location, objective, survey_cost, equipment_summary, status, documents_count, photos_count, progress_pct, activity_timeline)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14::jsonb) RETURNING *`,
      [
        code,
        body.projectId || null,
        body.leadUserId || user?.id || null,
        body.assignedEmployees || user?.fullName || 'Survey Team',
        body.visitDate || new Date().toISOString().slice(0, 10),
        body.location || 'Field Site',
        body.objective || 'Field Survey Activity',
        Number(body.surveyCost || 0),
        body.equipmentSummary || 'GNSS + Total Station',
        body.status || 'active',
        Number(body.documentsCount || 1),
        Number(body.photosCount || 4),
        Number(body.progressPct || 50),
        JSON.stringify(
          Array.isArray(body.activityTimeline) && body.activityTimeline.length
            ? body.activityTimeline
            : [{ time: '09:00 AM', text: `Field visit initiated at ${body.location || 'site'}.` }],
        ),
      ],
    );
    return res.rows[0];
  }

  async decideSurveyLog(id: string, status: string) {
    const next = ['approved', 'in_review', 'active', 'revision_requested'].includes(status) ? status : 'approved';
    const res = await this.db.query(
      `UPDATE survey_activity_logs SET status = $1, progress_pct = CASE WHEN $1 = 'approved' THEN 100 ELSE progress_pct END WHERE id = $2 RETURNING *`,
      [next, id],
    );
    return res.rows[0];
  }
}
