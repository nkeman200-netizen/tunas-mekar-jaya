import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/widgets/address_form_fields.dart';

class AddressFormPage extends StatefulWidget {
  const AddressFormPage({
    required this.isEditMode,
    required this.onSaved,
    this.editAddressId,
    this.onBack,
    super.key,
  });

  final bool isEditMode;
  final int? editAddressId;
  final VoidCallback onSaved;
  final VoidCallback? onBack;

  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _labelCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _postalCtrl = TextEditingController();
  final _fullAddrCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _hydratedFromEdit = false;
  bool _showRegionErrors = false;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _postalCtrl.dispose();
    _fullAddrCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _hydrateControllersOnce(UserAddress? address) {
    if (_hydratedFromEdit || address == null) {
      return;
    }
    _hydratedFromEdit = true;
    _labelCtrl.text = address.label ?? '';
    _recipientCtrl.text = address.recipientName;
    _phoneCtrl.text = address.recipientPhone;
    _postalCtrl.text = address.postalCode ?? '';
    _fullAddrCtrl.text = address.fullAddress;
    _notesCtrl.text = address.handlingNotes ?? '';
  }

  void _handleSubmit(AddressFormState state) {
    setState(() => _showRegionErrors = true);
    final validForm = _formKey.currentState?.validate() ?? false;
    final hasRegions = state.selectedProvince != null &&
        state.selectedCity != null &&
        state.selectedSubdistrict != null;

    if (!validForm || !hasRegions) {
      return;
    }

    context.read<AddressFormCubit>().submit(
          label: _labelCtrl.text,
          recipientName: _recipientCtrl.text,
          recipientPhone: _phoneCtrl.text,
          postalCode: _postalCtrl.text,
          fullAddress: _fullAddrCtrl.text,
          handlingNotes: _notesCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddressFormCubit, AddressFormState>(
      listenWhen: (previous, current) =>
          (previous.editingAddress == null && current.editingAddress != null) ||
          (previous.savedAddress == null && current.savedAddress != null),
      listener: (context, state) {
        if (state.editingAddress != null) {
          _hydrateControllersOnce(state.editingAddress);
        }
        if (state.savedAddress != null) {
          widget.onSaved();
        }
      },
      builder: (context, state) {
        _hydrateControllersOnce(state.editingAddress);

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(widget.isEditMode ? 'Ubah Alamat' : 'Tambah Alamat'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.borderSubtle),
            ),
          ),
          body: _buildBody(context, state),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AddressFormState state) {
    if (state.isLoadingInitial) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.initialLoadFailure != null && state.editingAddress == null) {
      final canRetry = !state.isNotFound && widget.editAddressId != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.isNotFound
                    ? 'Alamat tidak ditemukan atau sudah dihapus.'
                    : state.initialLoadFailure!.message,
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              if (canRetry)
                ElevatedButton(
                  key: const Key('address_form_retry_btn'),
                  onPressed: () => context
                      .read<AddressFormCubit>()
                      .initializeEdit(addressId: widget.editAddressId!),
                  child: const Text('Coba Lagi'),
                )
              else
                OutlinedButton(
                  key: const Key('address_form_error_back_btn'),
                  onPressed:
                      widget.onBack ?? () => Navigator.of(context).maybePop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                  ),
                  child: const Text('Kembali'),
                ),
            ],
          ),
        ),
      );
    }

    return AddressFormFields(
      formKey: _formKey,
      state: state,
      isEditMode: widget.isEditMode,
      showRegionErrors: _showRegionErrors,
      labelCtrl: _labelCtrl,
      recipientCtrl: _recipientCtrl,
      phoneCtrl: _phoneCtrl,
      postalCtrl: _postalCtrl,
      fullAddrCtrl: _fullAddrCtrl,
      notesCtrl: _notesCtrl,
      onSubmit: () => _handleSubmit(state),
    );
  }
}
