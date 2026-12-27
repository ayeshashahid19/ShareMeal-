import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/user_repository.dart';
import '../../services/image_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../shared/map_picker_screen.dart';

/// Profile tab, used by all roles.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const SizedBox();
    return PageBody(
      children: [
        AppCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.primarySoft,
                child: Text(
                  user.displayName.isEmpty
                      ? '?'
                      : user.displayName[0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(user.role.label),
                    if (user.role != UserRole.admin) ...[
                      const SizedBox(height: 6),
                      StatusChip(
                        user.verificationStatus.label,
                        verificationTone(user.verificationStatus),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (user.role != UserRole.admin) VerificationNotice(user),
        AppCard(child: UserDetails(user)),
        _Link(Icons.edit_outlined, 'Edit profile', '/profile/edit'),
        _Link(Icons.settings_outlined, 'Settings', '/settings'),
        _Link(Icons.help_outline, 'Help and support', '/help'),
        _Link(Icons.info_outline, 'About ShareMeal', '/about'),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.label, this.path);
  final IconData icon;
  final String label;
  final String path;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppColors.primary),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(path),
  );
}

class UserDetails extends StatelessWidget {
  const UserDetails(this.user, {super.key});
  final AppUser user;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (user.isOrganization) ...[
        InfoRow(Icons.person_outline, 'Contact person', user.name),
        InfoRow(
          Icons.badge_outlined,
          'Registration number',
          user.registrationNumber,
        ),
      ],
      InfoRow(Icons.mail_outline, 'Email', user.email),
      InfoRow(Icons.phone_outlined, 'Phone', user.phone),
      InfoRow(
        Icons.place_outlined,
        'Address',
        [
          user.address,
          user.area,
          user.city,
        ].where((s) => s.isNotEmpty).join(', '),
      ),
      if (user.description.isNotEmpty)
        InfoRow(Icons.notes, 'About', user.description),
      InfoRow(Icons.event_outlined, 'Joined', formatDate(user.createdAt)),
    ],
  );
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final AppUser _user = context.read<SessionProvider>().user!;
  late final _name = TextEditingController(text: _user.name);
  late final _phone = TextEditingController(text: _user.phone);
  late final _org = TextEditingController(text: _user.organizationName);
  late final _reg = TextEditingController(text: _user.registrationNumber);
  late final _address = TextEditingController(text: _user.address);
  late final _area = TextEditingController(text: _user.area);
  late final _city = TextEditingController(text: _user.city);
  late final _about = TextEditingController(text: _user.description);
  late LatLng? _location = _user.location;

  /// Identity cannot change during or after verification.
  bool get _locked =>
      _user.verificationStatus == VerificationStatus.pending ||
      _user.verificationStatus == VerificationStatus.verified;

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _org,
      _reg,
      _address,
      _area,
      _city,
      _about,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await context.read<UserRepository>().updateProfile(
      _user.id,
      ProfileInput(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        city: titleCase(_city.text),
        area: titleCase(_area.text),
        address: _address.text.trim(),
        organizationName: _org.text.trim(),
        registrationNumber: _reg.text.trim(),
        description: _about.text.trim(),
        location: _location,
      ),
    );
    if (!mounted) return;
    showMessage(context, 'Profile saved');
    context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit profile')),
    body: Form(
      key: _form,
      child: PageBody(
        children: [
          if (_user.isOrganization) ...[
            AppField(
              controller: _org,
              label: '${_user.role.label} name',
              icon: Icons.business_outlined,
              enabled: !_locked,
              capital: TextCapitalization.words,
              validator: Validators.length('Name', min: 2, max: 80),
            ),
            AppField(
              controller: _reg,
              label: 'Registration or licence number',
              icon: Icons.badge_outlined,
              enabled: !_locked,
              capital: TextCapitalization.characters,
              validator: Validators.length('Number', min: 3, max: 40),
            ),
          ],
          AppField(
            controller: _name,
            label: _user.isOrganization ? 'Contact person' : 'Full name',
            icon: Icons.person_outline,
            capital: TextCapitalization.words,
            validator: Validators.length('Name', min: 2, max: 80),
          ),
          AppField(
            controller: _phone,
            label: 'Phone',
            icon: Icons.phone_outlined,
            keyboard: TextInputType.phone,
            validator: Validators.phone,
          ),
          AppField(
            controller: _address,
            label: 'Street address',
            icon: Icons.home_outlined,
            validator: Validators.length('Address', min: 3, max: 120),
          ),
          AppField(
            controller: _area,
            label: 'Area',
            icon: Icons.map_outlined,
            capital: TextCapitalization.words,
            validator: Validators.length('Area', max: 60),
          ),
          AppField(
            controller: _city,
            label: 'City',
            icon: Icons.location_city,
            capital: TextCapitalization.words,
            validator: Validators.length('City', min: 2, max: 60),
          ),
          LocationField(
            value: _location,
            label: 'Map location (used for distances)',
            onChanged: (p) => setState(() => _location = p),
          ),
          AppField(
            controller: _about,
            label: 'About (optional)',
            lines: 4,
            validator: Validators.length('About', max: 500),
          ),
          AsyncButton(label: 'Save profile', onPressed: _save),
        ],
      ),
    ),
  );
}

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  Uint8List? _photo;

  Future<void> _submit(AppUser user) async {
    final images = context.read<ImageService>();
    final users = context.read<UserRepository>();
    String? path;
    if (_photo != null) {
      try {
        path = await images.uploadPrivate('verification', user.id, _photo!);
      } catch (_) {
        if (!mounted) return;
        final go = await confirm(
          context,
          title: 'Photo could not be uploaded',
          message: 'You can submit without the document. The admin will review your written details.',
          action: 'Submit without photo',
        );
        if (!go) return;
      }
    }
    await users.submitVerification(user.id, path);
    if (!mounted) return;
    showMessage(context, 'Submitted for review');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Verify account')),
      body: PageBody(
        children: [
          const Text(
            'An admin checks each account so that food only reaches genuine organisations and people.',
          ),
          const SizedBox(height: Gap.md),
          AppCard(child: UserDetails(user)),
          if (!user.isProfileComplete)
            NoticeCard(
              icon: Icons.edit_note,
              title: 'Complete your profile first',
              message: 'Phone, address, city and any registration are needed.',
              action: OutlinedButton(
                onPressed: () => context.push('/profile/edit'),
                child: const Text('Edit profile'),
              ),
            )
          else ...[
            const SectionTitle('Document photo (recommended)'),
            Text(
              user.isOrganization
                  ? 'Your registration or licence certificate.'
                  : 'A student or organisation card that shows your name.',
            ),
            const SizedBox(height: Gap.sm),
            PhotoPicker(
              bytes: _photo,
              onChanged: (b) => setState(() => _photo = b),
            ),
            const SizedBox(height: Gap.md),
            AsyncButton(
              label: 'Submit for review',
              onPressed: () => _submit(user),
            ),
          ],
        ],
      ),
    );
  }
}

/// Preview with camera and gallery buttons.
class PhotoPicker extends StatelessWidget {
  const PhotoPicker({
    super.key,
    required this.bytes,
    required this.onChanged,
    this.existingUrl,
  });
  final Uint8List? bytes;
  final String? existingUrl;
  final ValueChanged<Uint8List> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget button(String label, IconData icon, ImageSource source) => Expanded(
      child: AsyncButton(
        label: label,
        icon: icon,
        kind: ButtonKind.outlined,
        onPressed: () async {
          final b = await context.read<ImageService>().pick(source);
          if (b != null) onChanged(b);
        },
      ),
    );
    final image = bytes != null
        ? Image.memory(bytes!, fit: BoxFit.cover)
        : existingUrl != null
        ? Image.network(
            existingUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported),
          )
        : null;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Gap.radius),
          child: Container(
            height: 170,
            width: double.infinity,
            color: AppColors.primarySoft,
            child:
                image ??
                const Icon(
                  Icons.add_a_photo_outlined,
                  size: 44,
                  color: AppColors.primary,
                ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        Row(
          children: [
            button('Camera', Icons.camera_alt_outlined, ImageSource.camera),
            const SizedBox(width: 10),
            button('Gallery', Icons.photo_outlined, ImageSource.gallery),
          ],
        ),
      ],
    );
  }
}
