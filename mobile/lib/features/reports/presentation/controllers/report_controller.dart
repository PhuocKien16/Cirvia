import 'package:flutter/foundation.dart';
import '../../domain/models/report_model.dart';
import '../../domain/models/report_reason.dart';
import '../../domain/models/report_target_type.dart';
import '../../domain/repositories/report_repository.dart';

class ReportController extends ChangeNotifier {
  final ReportRepository _reportRepository;

  bool _isSubmitting = false;
  String? _errorMessage;
  int _session = 0;
  bool _disposed = false;
  bool _current(int session) => !_disposed && session == _session;

  ReportController(this._reportRepository);

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  void resetState() {
    if (_disposed) return;
    _session++;
    _isSubmitting = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<ReportModel?> submitReport({
    required ReportTargetType targetType,
    required int targetId,
    required ReportReason reason,
    String? detail,
  }) async {
    if (_isSubmitting) return null;
    final session = _session;

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final report = await _reportRepository.submitReport(
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        detail: detail,
      );
      if (!_current(session)) return null;
      _isSubmitting = false;
      notifyListeners();
      return report;
    } catch (e) {
      if (!_current(session)) return null;
      _errorMessage = e.toString();
      _isSubmitting = false;
      notifyListeners();
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    super.dispose();
  }
}
