import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/result.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/application/auth_state.dart';
import '../../data/profile_repository.dart';

/// Edits the fields the backend lets a partner change themselves
/// (`PATCH /food/delivery/profile`: name, address, city, state) and the profile
/// photo (`POST /food/delivery/profile/photo-base64`). Phone, vehicle and KYC
/// documents are deliberately read-only here — they are verified by admin.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();

  String? _photoUrl;
  String _phone = '';
  bool _saving = false;
  bool _uploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    if (auth is AuthAuthenticated) {
      final u = auth.user;
      _name.text = u.name;
      _address.text = u.address ?? '';
      _city.text = u.city ?? '';
      _state.text = u.state ?? '';
      _photoUrl = u.profilePhoto;
      _phone = '${u.countryCode ?? ''} ${u.phone}'.trim();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _city.dispose();
    _state.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 80,
    );
    if (picked == null) return;

    setState(() => _uploadingPhoto = true);
    final bytes = await picked.readAsBytes();
    final result = await ref
        .read(profileRepositoryProvider)
        .uploadProfilePhotoBase64(base64Encode(bytes));
    if (!mounted) return;
    setState(() => _uploadingPhoto = false);

    result.when(
      success: (partner) {
        setState(() => _photoUrl = partner.profilePhoto);
        ref.read(authControllerProvider.notifier).checkAuthStatus();
        _toast('Profile photo updated');
      },
      failure: (e) => _toast(e.message),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final result = await ref.read(profileRepositoryProvider).updateProfile({
      'name': _name.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'state': _state.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);

    result.when(
      success: (_) {
        ref.read(authControllerProvider.notifier).checkAuthStatus();
        _toast('Profile updated');
        context.pop();
      },
      failure: (e) => _toast(e.message),
    );
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
    contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhoto = _photoUrl != null && _photoUrl!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20.w,
              16.h,
              20.w,
              20.h + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 48.r,
                              backgroundColor: theme.primaryColor.withValues(
                                alpha: 0.12,
                              ),
                              backgroundImage: hasPhoto
                                  ? NetworkImage(
                                      AppConstants.resolveMediaUrl(_photoUrl),
                                    )
                                  : null,
                              child: hasPhoto
                                  ? null
                                  : Icon(
                                      Icons.person,
                                      size: 44.sp,
                                      color: theme.primaryColor,
                                    ),
                            ),
                            if (_uploadingPhoto)
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black38,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: theme.primaryColor,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _uploadingPhoto ? null : _pickPhoto,
                                  child: Padding(
                                    padding: EdgeInsets.all(8.r),
                                    child: Icon(
                                      Icons.camera_alt_rounded,
                                      size: 18.sp,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 24.h),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration('Full name'),
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'Please enter your name'
                            : null,
                      ),
                      SizedBox(height: 14.h),
                      TextFormField(
                        initialValue: _phone,
                        enabled: false,
                        decoration: _decoration(
                          'Phone number',
                          hint: 'Cannot be changed',
                        ),
                      ),
                      SizedBox(height: 14.h),
                      TextFormField(
                        controller: _address,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration('Address'),
                      ),
                      SizedBox(height: 14.h),
                      TextFormField(
                        controller: _city,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: _decoration('City'),
                      ),
                      SizedBox(height: 14.h),
                      TextFormField(
                        controller: _state,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _save(),
                        decoration: _decoration('State'),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        'Vehicle details and documents are verified by admin and '
                        'can be viewed under Documents.',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      SizedBox(
                        height: 52.h,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                  ),
                                )
                              : const Text('Save changes'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
