import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';

class ContactPhoneButton extends StatefulWidget {
  const ContactPhoneButton({
    super.key,
    required this.onPhoneSelected,
    this.iconColor,
  });

  final ValueChanged<String> onPhoneSelected;
  final Color? iconColor;

  @override
  State<ContactPhoneButton> createState() => _ContactPhoneButtonState();
}

class _ContactPhoneButtonState extends State<ContactPhoneButton> {
  static const _channel = MethodChannel('fillbill/contact_picker');
  static final _formatting = RegExp(r'[\s().-]');
  static final _mobileNumber = RegExp(r'^(?:\+?62|0)?(8[0-9]{8,12})$');

  bool _isPicking = false;

  Future<void> _pickPhoneNumber() async {
    setState(() => _isPicking = true);
    try {
      final selected = await _channel.invokeMethod<String>('pickPhoneNumber');
      if (!mounted || selected == null) return;

      final mobile = _mobileNumber
          .firstMatch(selected.replaceAll(_formatting, ''))
          ?.group(1);
      if (mobile == null) {
        _showMessage('Pilih kontak dengan nomor ponsel Indonesia yang valid.');
        return;
      }
      widget.onPhoneSelected('0$mobile');
    } on PlatformException catch (error) {
      _showMessage(
        error.code == 'MISSING_PHONE'
            ? 'Nomor telepon tidak ditemukan pada kontak ini.'
            : 'Kontak tidak dapat dibuka. Masukkan nomor secara manual.',
      );
    } on MissingPluginException {
      _showMessage('Kontak tidak dapat dibuka. Masukkan nomor secara manual.');
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return const SizedBox.shrink();
    }
    return IconButton(
      icon: Icon(
        Icons.contact_phone_outlined,
        color: widget.iconColor ?? AppColors.primaryNavy,
      ),
      tooltip: 'Pilih dari Buku Kontak',
      onPressed: _isPicking ? null : _pickPhoneNumber,
    );
  }
}
