import '../models/absensi_model.dart';

const _pendingApprovalStatuses = {
  'pending',
  'menunggu',
  'waiting',
  'in_review',
  'diproses',
};

const _approvedStatuses = {'approved', 'disetujui'};
const _rejectedStatuses = {'rejected', 'ditolak'};

bool hasAttendanceApprovalRequest(Absensi absensi) {
  if (absensi.hasApprovalRequest != null) {
    return absensi.hasApprovalRequest!;
  }

  if (absensi.approval != null) return true;

  if (absensi.submissionType?.trim().isNotEmpty == true) return true;

  final type = absensi.tipe?.toLowerCase().trim();
  return const {'lupa_keduanya', 'pengajuan_lampau'}.contains(type);
}

bool isPendingCheckoutApproval(Absensi absensi) =>
    absensi.checkOutAt?.trim().isNotEmpty == true &&
    absensi.submissionType?.toLowerCase().trim() != 'pengajuan_lampau' &&
    isApprovalWorkflowPending(absensi.statusApproval ?? '');

bool isApprovalWorkflowPending(String status) =>
    _pendingApprovalStatuses.contains(status.toLowerCase().trim());

bool isApprovalWorkflowApproved(String status) {
  final normalized = status.toLowerCase().trim();
  return _approvedStatuses.contains(normalized) || normalized == 'done';
}

bool isApprovalWorkflowRejected(String status) =>
    _rejectedStatuses.contains(status.toLowerCase().trim());

bool hasDisplayableApprovalWorkflow(Map<String, dynamic>? workflow) {
  if (workflow == null || workflow.isEmpty) return false;
  return workflow.values.any((value) {
    final status = (value ?? '').toString();
    return isApprovalWorkflowPending(status) ||
        isApprovalWorkflowApproved(status) ||
        isApprovalWorkflowRejected(status);
  });
}
