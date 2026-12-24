import '../../domain/entities/user_lead_link.dart';
import '../../domain/repositories/user_lead_link_repository.dart';

/// Direct 1:1 user-to-lead-assignee mapping for the live unified backend,
/// where every employee shares one single `User.id` across Auth, Leads,
/// Calling, and Tasks.
class ApiUserLeadLinkRepository implements UserLeadLinkRepository {
  const ApiUserLeadLinkRepository();

  @override
  Future<UserLeadLink?> getLinkForUser(String crmUserId) async {
    if (crmUserId.trim().isEmpty) return null;
    return UserLeadLink(crmUserId: crmUserId, leadAssigneeId: crmUserId);
  }
}
