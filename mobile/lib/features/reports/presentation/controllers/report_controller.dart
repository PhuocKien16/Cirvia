import 'package:flutter/foundation.dart';
import '../../domain/models/report_model.dart';
import '../../domain/models/report_reason.dart';
import '../../domain/models/report_target_type.dart';
import '../../domain/repositories/report_repository.dart';

class ReportController extends ChangeNotifier {
  final ReportRepository _reportRepository;

  bool _isSubmitting = false;
  String? _errorMessage;

  ReportController(this._reportRepository);

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  void resetState() {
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
      _isSubmitting = false;
      notifyListeners();
      return report;
    } catch (e) {
      _errorMessage = e.toString();
      _isSubmitting = false;
      notifyListeners();
      rethrow;
    }
  }
}

