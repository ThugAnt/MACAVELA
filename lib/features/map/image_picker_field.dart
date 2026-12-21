import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_settings.dart';
import '../../data/supabase_api.dart';

/// Qalereyadan şəkil seçib Supabase-ə yükləyən sahə.
/// Yüklənən şəkilin ünvanı [onChanged] ilə qaytarılır.
class ImagePickerField extends StatefulWidget {
  const ImagePickerField({
    super.key,
    this.label = '',
    this.initialUrl = '',
    required this.onChanged,
    this.compact = false,
  });

  final String label;
  final String initialUrl;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  State<ImagePickerField> createState() => _ImagePickerFieldState();
}

class _ImagePickerFieldState extends State<ImagePickerField> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _bytes;
  late String _url = widget.initialUrl;
  bool _busy = false;

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return 'jpg';
    return name.substring(dot + 1).toLowerCase();
  }

  Future<void> _pick() async {
    if (_busy) return;
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _busy = true;
    });
    try {
      final url = await Api.uploadImage(bytes, extension: _extension(file.name));
      if (!mounted) return;
      if (url == null || url.isEmpty) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('image.adminOnly')),
          ),
        );
        return;
      }
      setState(() {
        _url = url;
        _busy = false;
      });
      widget.onChanged(url);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    }
  }

  Widget _preview(double size) {
    final bytes = _bytes;
    final image = bytes != null
        ? Image.memory(bytes, fit: BoxFit.cover)
        : (_url.isNotEmpty
            ? Image.network(
                _url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.image_not_supported_outlined),
              )
            : const Icon(Icons.add_photo_alternate_outlined));
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: _busy
            ? const Center(
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : image,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return Row(
        children: [
          _preview(56),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: Text(context.tr('common.photoAdd')),
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          _preview(72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label.isEmpty
                      ? context.tr('common.photoAdd')
                      : widget.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  _url.isEmpty
                      ? context.tr('image.none')
                      : context.tr('image.added'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(context.tr(
                      _url.isEmpty ? 'common.photoAdd' : 'image.change')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
