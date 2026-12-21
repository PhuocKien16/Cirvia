import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../shared/theme/community_theme.dart';

/// One real input keeps paste/autofill/backspace intact; six visual cells only.
class AuthOtpField extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  const AuthOtpField(
      {super.key, required this.controller, this.enabled = true});
  @override
  State<AuthOtpField> createState() => _AuthOtpFieldState();
}

class _AuthOtpFieldState extends State<AuthOtpField> {
  final _focus = FocusNode();
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textHeight = MediaQuery.textScalerOf(context).scale(26);
    final height = math.max(56.0, textHeight + 24);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Mã xác thực',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: CommunityTheme.of(context).textSupportingColor)),
      const SizedBox(height: 8),
      Stack(children: [
        ExcludeSemantics(
            child: IgnorePointer(
                child: AnimatedBuilder(
                    animation: Listenable.merge([widget.controller, _focus]),
                    builder: (context, _) {
                      final value = widget.controller.text;
                      final selection = widget.controller.selection;
                      final active = (selection.isValid
                              ? selection.extentOffset
                              : value.length)
                          .clamp(0, 5);
                      return SizedBox(
                          height: height,
                          child: Row(children: [
                            for (var i = 0; i < 6; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              Expanded(
                                  child: Container(
                                      key: ValueKey('auth-otp-cell-$i'),
                                      decoration: BoxDecoration(
                                          color: CommunityTheme.of(context)
                                              .surfaceColor,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                              color: widget.enabled && _focus.hasFocus && i == active
                                                  ? CommunityTheme.of(context)
                                                      .primaryColor
                                                  : CommunityTheme.of(context)
                                                      .inputBorderColor,
                                              width: widget.enabled &&
                                                      _focus.hasFocus &&
                                                      i == active
                                                  ? 1.5
                                                  : 1)),
                                      alignment: Alignment.center,
                                      child: Text(
                                          i < value.length ? value[i] : '',
                                          style: TextStyle(
                                              fontSize: 26,
                                              height: 1,
                                              fontWeight: FontWeight.w600,
                                              color: CommunityTheme.of(context).textPrimaryColor)))),
                            ],
                          ]));
                    }))),
        Semantics(
            label: 'Mã xác thực gồm 6 chữ số',
            child: TextFormField(
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6)
                ],
                maxLength: 6,
                showCursor: false,
                style: const TextStyle(
                    fontSize: 26, height: 1, color: Colors.transparent),
                decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.transparent,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                        vertical: (height - textHeight) / 2),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    counterText: '',
                    errorMaxLines: 3),
                validator: (value) =>
                    RegExp(r'^[0-9]{6}$').hasMatch(value ?? '')
                        ? null
                        : 'Vui lòng nhập đủ 6 chữ số')),
      ]),
    ]);
  }
}
