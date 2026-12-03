import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// نتیجه فرم ایجاد یا ویرایش پلی‌لیست
typedef PlaylistFormResult = ({
  String name,
  String description,
  bool isPublic,
});

/// دیالوگ مستقل برای ایجاد یا ویرایش پلی‌لیست که چرخه عمر کنترلرها را در State.dispose مدیریت می‌کند
class PlaylistFormDialog extends StatefulWidget {
  final String title;
  final String confirmLabel;
  final String initialName;
  final String initialDescription;
  final bool initialIsPublic;

  const PlaylistFormDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.initialName = '',
    this.initialDescription = '',
    this.initialIsPublic = false,
  });

  @override
  State<PlaylistFormDialog> createState() => _PlaylistFormDialogState();
}

class _PlaylistFormDialogState extends State<PlaylistFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late bool _isPublic;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _descCtrl = TextEditingController(text: widget.initialDescription);
    _isPublic = widget.initialIsPublic;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop<PlaylistFormResult>((
      name: name,
      description: _descCtrl.text.trim(),
      isPublic: _isPublic,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.title, style: const TextStyle(color: AppColors.textPrimary)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: const InputDecoration(labelText: 'نام پلی‌لیست'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppColors.primary,
            title: const Text(
              'پلی‌لیست عمومی',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
            ),
            value: _isPublic,
            onChanged: (val) => setState(() => _isPublic = val),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('انصراف', style: TextStyle(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(80, 40)),
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
