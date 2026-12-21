import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../domain/reaction.dart';
import '../domain/reaction_repository.dart';

class ReactionController extends ChangeNotifier
    implements ReactionReadObserver {
  final ReactionRepository repository;
  ReactionController(this.repository);
  int? userId;
  int _session = 0, _order = 0;
  final Map<ReactionTarget, ReactionSummary> _known = {};
  final Map<ReactionTarget, int> _versions = {}, _accepted = {};
  final Set<ReactionTarget> _busy = {}, _denied = {};
  final Map<ReactionTarget, String> _errors = {};
  bool busy(ReactionTarget target) => _busy.contains(target);
  int get sessionRevision => _session;
  (int, int) revisionFor(ReactionTarget target) =>
      (_versions[target] ?? 0, _accepted[target] ?? 0);
  void revokeAccess(ReactionTarget target) {
    // Invalidate aggregate reads started before this authorization failure.
    _versions[target] = (_versions[target] ?? 0) + 1;
    _revoke(target);
    _errors[target] = 'Nội dung không còn khả dụng để bày tỏ cảm xúc.';
    notifyListeners();
  }

  void acceptReadAccess(ReactionTarget target) {
    if (_denied.remove(target)) {
      _errors.remove(target);
      notifyListeners();
    }
  }

  bool denied(ReactionTarget target) => _denied.contains(target);
  String? error(ReactionTarget target) => _errors[target];
  ReactionSummary? value(ReactionTarget target, [ReactionSummary? initial]) =>
      userId == null || denied(target) ? null : _known[target] ?? initial;
  void bindSession(int? id) {
    clear();
    userId = id;
  }

  void clear() {
    _session++;
    userId = null;
    _known.clear();
    _versions.clear();
    _accepted.clear();
    _busy.clear();
    _denied.clear();
    _errors.clear();
    notifyListeners();
  }

  @override
  ReactionReadStamp beginRead() =>
      ReactionReadStamp(_session, ++_order, Map.of(_versions));
  @override
  void acceptRead(ReactionTarget target, ReactionSummary? summary,
      ReactionReadStamp stamp) {
    if (stamp.session != _session ||
        userId == null ||
        busy(target) ||
        (stamp.versions[target] ?? 0) != (_versions[target] ?? 0) ||
        stamp.order < (_accepted[target] ?? 0)) {
      return;
    }
    _accepted[target] = stamp.order;
    if (summary == null) {
      _known.remove(target);
      _denied.add(target);
    } else {
      _known[target] = summary;
      _denied.remove(target);
    }
    _errors.remove(target);
    notifyListeners();
  }

  void _revoke(ReactionTarget target) {
    _known.remove(target);
    _denied.add(target);
  }

  bool _access(Object error) =>
      error is ApiException && [401, 403, 404].contains(error.statusCode);
  String _message(Object error) => _access(error)
      ? 'Nội dung không còn khả dụng để bày tỏ cảm xúc.'
      : 'Chưa xác nhận cập nhật cảm xúc. Vui lòng thử lại.';
  Future<bool> refresh(ReactionTarget target) async {
    if (userId == null || busy(target)) return false;
    final stamp = beginRead();
    try {
      final summary = await repository.read(target);
      if (stamp.session != _session) return false;
      acceptRead(target, summary, stamp);
      return !denied(target);
    } catch (e) {
      if (stamp.session == _session) {
        if (_access(e)) _revoke(target);
        _errors[target] = _message(e);
        notifyListeners();
      }
      return false;
    }
  }

  Future<bool> set(ReactionTarget target, ReactionType? type,
      {ReactionSummary? initial}) async {
    if (userId == null || busy(target) || denied(target)) return false;
    if (!_known.containsKey(target) && initial != null) {
      _known[target] = initial;
    }
    final session = _session;
    _versions[target] = (_versions[target] ?? 0) + 1;
    _busy.add(target);
    _errors.remove(target);
    notifyListeners();
    var success = false;
    try {
      final confirmed = await repository.set(target, type);
      if (session != _session) return false;
      if (confirmed.myReaction != type) {
        throw ApiException('Chưa xác nhận cảm xúc được chọn.');
      }
      _known[target] = confirmed;
      success = true;
    } catch (e) {
      if (session != _session) return false;
      if (_access(e)) {
        _revoke(target);
      } else {
        try {
          final current = await repository.read(target);
          if (session != _session) return false;
          _known[target] = current;
          success = current.myReaction == type;
        } catch (readError) {
          if (session != _session) return false;
          if (_access(readError)) _revoke(target);
        }
      }
      if (!success) _errors[target] = _message(e);
    } finally {
      if (session == _session) {
        _versions[target] = (_versions[target] ?? 0) + 1;
        _busy.remove(target);
        notifyListeners();
      }
    }
    return success;
  }

  @override
  void dispose() {
    _session++;
    userId = null;
    _known.clear();
    super.dispose();
  }
}
