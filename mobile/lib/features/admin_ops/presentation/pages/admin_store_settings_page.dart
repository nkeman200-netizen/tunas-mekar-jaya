import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/cubit/admin_store_settings_state.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/presentation/widgets/admin_store_settings_form.dart';

class AdminStoreSettingsPage extends StatefulWidget {
  const AdminStoreSettingsPage({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  State<AdminStoreSettingsPage> createState() => _AdminStoreSettingsPageState();
}

class _AdminStoreSettingsPageState extends State<AdminStoreSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _storeNameCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _originProvCtrl = TextEditingController();
  final _originCityCtrl = TextEditingController();
  final _originSubCtrl = TextEditingController();
  final _originLabelCtrl = TextEditingController();
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _hydrateOnce(context.read<AdminStoreSettingsCubit>().state.settings);
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _feeCtrl.dispose();
    _whatsappCtrl.dispose();
    _addressCtrl.dispose();
    _originProvCtrl.dispose();
    _originCityCtrl.dispose();
    _originSubCtrl.dispose();
    _originLabelCtrl.dispose();
    super.dispose();
  }

  void _hydrateOnce(StoreSettings? settings, {bool force = false}) {
    if ((!force && _hydrated) || settings == null) {
      return;
    }
    _hydrated = true;
    _storeNameCtrl.text = settings.storeName;
    _feeCtrl.text = settings.protectivePackagingFee.toString();
    _whatsappCtrl.text = settings.whatsappNumber;
    _addressCtrl.text = settings.storeAddress;
    _originProvCtrl.text = settings.originProvinceId?.toString() ?? '';
    _originCityCtrl.text = settings.originCityId?.toString() ?? '';
    _originSubCtrl.text = settings.originSubdistrictId?.toString() ?? '';
    _originLabelCtrl.text = settings.originLabel ?? '';
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    int? parseOpt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : int.parse(c.text.trim());

    context.read<AdminStoreSettingsCubit>().saveSettings(
          UpdateStoreSettingsInput(
            storeName: _storeNameCtrl.text,
            originProvinceId: parseOpt(_originProvCtrl),
            originCityId: parseOpt(_originCityCtrl),
            originSubdistrictId: parseOpt(_originSubCtrl),
            originLabel: _originLabelCtrl.text,
            protectivePackagingFee: int.parse(_feeCtrl.text.trim()),
            whatsappNumber: _whatsappCtrl.text,
            storeAddress: _addressCtrl.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminStoreSettingsCubit, AdminStoreSettingsState>(
      listenWhen: (prev, curr) =>
          (prev.settings == null && curr.settings != null) ||
          (curr.savedNotice != null && prev.savedNotice != curr.savedNotice),
      listener: (context, state) {
        if (state.settings != null) {
          _hydrateOnce(state.settings, force: state.savedNotice != null);
        }
        if (state.savedNotice != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.savedNotice!)));
          context.read<AdminStoreSettingsCubit>().clearFeedback();
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Pengaturan Toko'),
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

  Widget _buildBody(BuildContext context, AdminStoreSettingsState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.loadFailure != null && state.settings == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.loadFailure!.message,
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () =>
                    context.read<AdminStoreSettingsCubit>().loadSettings(),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return AdminStoreSettingsForm(
      formKey: _formKey,
      state: state,
      storeNameCtrl: _storeNameCtrl,
      feeCtrl: _feeCtrl,
      whatsappCtrl: _whatsappCtrl,
      addressCtrl: _addressCtrl,
      originProvCtrl: _originProvCtrl,
      originCityCtrl: _originCityCtrl,
      originSubCtrl: _originSubCtrl,
      originLabelCtrl: _originLabelCtrl,
      onSubmit: _handleSubmit,
    );
  }
}
