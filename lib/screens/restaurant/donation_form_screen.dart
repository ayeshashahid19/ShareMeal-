import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../domain/workflow.dart';
import '../../models/app_user.dart';
import '../../models/donation.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/donation_repository.dart';
import '../../services/image_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/pick_date_time.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../general/account_screens.dart';
import '../shared/map_picker_screen.dart';

/// Loads an existing donation, then shows the form.
class EditDonationScreen extends StatefulWidget {
  const EditDonationScreen({super.key, required this.id});
  final String id;

  @override
  State<EditDonationScreen> createState() => _EditDonationScreenState();
}

class _EditDonationScreenState extends State<EditDonationScreen> {
  // Read once: live updates must not overwrite what is being typed.
  late final Future<Donation?> _donation = context
      .read<DonationRepository>()
      .watch(widget.id)
      .first;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _donation,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final d = s.data;
      final user = context.read<SessionProvider>().user;
      if (d == null || d.restaurantId != user?.id || !d.isEditable) {
        return Scaffold(
          appBar: AppBar(),
          body: const EmptyState(
            icon: Icons.edit_off_outlined,
            title: 'Cannot be edited',
            message: 'Only donations without reservations can be changed.',
          ),
        );
      }
      return DonationFormScreen(existing: d);
    },
  );
}

class DonationFormScreen extends StatefulWidget {
  const DonationFormScreen({super.key, this.existing});
  final Donation? existing;

  @override
  State<DonationFormScreen> createState() => _DonationFormScreenState();
}

class _DonationFormScreenState extends State<DonationFormScreen> {
  final _form = GlobalKey<FormState>();
  late final AppUser _user = context.read<SessionProvider>().user!;
  late final Donation? _old = widget.existing;
  late final _title = TextEditingController(text: _old?.title);
  late final _description = TextEditingController(text: _old?.description);
  late final _quantity = TextEditingController(
    text: _old?.totalQuantity.toString(),
  );
  late final _storage = TextEditingController(text: _old?.storage);
  late final _allergens = TextEditingController(text: _old?.allergens);
  late final _address = TextEditingController(
    text: _old?.address ?? _user.address,
  );
  late final _area = TextEditingController(text: _old?.area ?? _user.area);
  late final _city = TextEditingController(text: _old?.city ?? _user.city);
  late String _category = _old?.category ?? foodCategories.first;
  late String _unit = _old?.unit ?? quantityUnits.first;
  late DateTime _prepared = _old?.preparedAt ?? _minutesFromNow(-30);
  late DateTime _deadline = _old?.pickupDeadline ?? _minutesFromNow(4 * 60);
  late DateTime _expires = _old?.expiresAt ?? _minutesFromNow(6 * 60);
  late LatLng? _location = _old == null ? _user.location : _old.location;
  Uint8List? _photo;

  static DateTime _minutesFromNow(int m) {
    final t = DateTime.now().add(Duration(minutes: m));
    return DateTime(t.year, t.month, t.day, t.hour, t.minute);
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _quantity,
      _storage,
      _allergens,
      _address,
      _area,
      _city,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      // The button is always in view, so bring the problem into view as well.
      Scrollable.ensureVisible(
        invalid.first.context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 300),
      );
      showMessage(context, 'Please correct the highlighted fields.');
      return;
    }
    final timeError = Validators.donationTimes(
      prepared: _prepared,
      expires: _expires,
      deadline: _deadline,
      now: DateTime.now(),
    );
    if (timeError != null) throw WorkflowException(timeError);

    final repo = context.read<DonationRepository>();
    var imageUrl = _old?.imageUrl;
    if (_photo != null) {
      try {
        imageUrl = await context.read<ImageService>().uploadPublic(
          'donation_images',
          _user.id,
          _photo!,
        );
      } catch (_) {
        if (!mounted) return;
        final go = await confirm(
          context,
          title: 'Photo could not be uploaded',
          message: 'You can publish the donation without a new photo.',
          action: 'Publish without photo',
        );
        if (!go) return;
      }
    }
    final input = DonationInput(
      title: _title.text.trim(),
      category: _category,
      description: _description.text.trim(),
      quantity: int.parse(_quantity.text.trim()),
      unit: _unit,
      preparedAt: _prepared,
      expiresAt: _expires,
      pickupDeadline: _deadline,
      storage: _storage.text.trim(),
      allergens: _allergens.text.trim(),
      imageUrl: imageUrl,
      address: _address.text.trim(),
      city: titleCase(_city.text),
      area: titleCase(_area.text),
      location: _location,
    );
    if (_old == null) {
      await repo.create(_user, input);
    } else {
      await repo.update(_old.id, input);
    }
    if (!mounted) return;
    showMessage(context, _old == null ? 'Donation published' : 'Saved');
    context.pop();
  }

  Widget _time(
    String label,
    DateTime value,
    ValueChanged<DateTime> onChanged,
  ) => AppCard(
    onTap: () async {
      final now = DateTime.now();
      final t = await pickDateTime(
        context,
        initial: value,
        first: now.subtract(const Duration(days: 7)),
        last: now.add(const Duration(days: 60)),
      );
      if (t != null) setState(() => onChanged(t));
    },
    child: InfoRow(Icons.schedule, label, formatDateTime(value)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_old == null ? 'Donate food' : 'Edit donation')),
    // The button stays below the scrolling fields, so it is always visible.
    body: Column(
      children: [
        Expanded(
          child: Form(
            key: _form,
            // Not a lazy list: every field must exist to be validated.
            child: SingleChildScrollView(
              padding: Gap.page,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PhotoPicker(
                        bytes: _photo,
                        existingUrl: _old?.imageUrl,
                        onChanged: (b) => setState(() => _photo = b),
                      ),
                      const SectionTitle('Food'),
                      AppField(
                        controller: _title,
                        label: 'Food name',
                        validator: Validators.length(
                          'Food name',
                          min: 3,
                          max: 80,
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          for (final c in foodCategories)
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) => _category = v!,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppField(
                              controller: _quantity,
                              label: 'Quantity',
                              keyboard: TextInputType.number,
                              validator: Validators.quantity,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: _unit,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                              ),
                              items: [
                                for (final u in quantityUnits)
                                  DropdownMenuItem(value: u, child: Text(u)),
                              ],
                              onChanged: (v) => _unit = v!,
                            ),
                          ),
                        ],
                      ),
                      AppField(
                        controller: _description,
                        label: 'Description',
                        lines: 4,
                        validator: Validators.length('Description', max: 1000),
                      ),
                      const SectionTitle('Time'),
                      _time('Prepared at', _prepared, (t) => _prepared = t),
                      _time('Pickup deadline', _deadline, (t) => _deadline = t),
                      _time('Food expires at', _expires, (t) => _expires = t),
                      const SectionTitle('Food safety'),
                      AppField(
                        controller: _storage,
                        label: 'Storage conditions',
                        hint: 'For example: keep refrigerated',
                        validator: Validators.length(
                          'Storage',
                          min: 3,
                          max: 200,
                        ),
                      ),
                      AppField(
                        controller: _allergens,
                        label: 'Allergens',
                        hint: 'For example: nuts, milk, or none',
                        validator: Validators.length(
                          'Allergens',
                          min: 2,
                          max: 200,
                        ),
                      ),
                      const SectionTitle('Pickup location'),
                      AppField(
                        controller: _address,
                        label: 'Address',
                        validator: Validators.length(
                          'Address',
                          min: 3,
                          max: 200,
                        ),
                      ),
                      AppField(
                        controller: _area,
                        label: 'Area',
                        capital: TextCapitalization.words,
                        validator: Validators.length('Area', max: 60),
                      ),
                      AppField(
                        controller: _city,
                        label: 'City',
                        capital: TextCapitalization.words,
                        validator: Validators.length('City', min: 2, max: 60),
                      ),
                      LocationField(
                        value: _location,
                        label: 'Map location (helps nearby NGOs find it)',
                        onChanged: (p) => setState(() => _location = p),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SizedBox(
                  width: double.infinity,
                  child: AsyncButton(
                    label: _old == null ? 'Publish donation' : 'Save changes',
                    onPressed: _submit,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
