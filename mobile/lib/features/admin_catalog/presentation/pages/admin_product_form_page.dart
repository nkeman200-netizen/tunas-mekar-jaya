import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_form_fields.dart';

class AdminProductFormPage extends StatefulWidget {
  const AdminProductFormPage({
    required this.isEditMode,
    required this.imagePickerService,
    required this.onSaved,
    this.editProductId,
    this.onBack,
    super.key,
  });

  final bool isEditMode;
  final int? editProductId;
  final ProductImagePickerService imagePickerService;
  final VoidCallback onSaved;
  final ValueChanged<bool>? onBack;

  @override
  State<AdminProductFormPage> createState() => _AdminProductFormPageState();
}

class _AdminProductFormPageState extends State<AdminProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _weightCtrl = TextEditingController(text: '500');
  final _potSizeCtrl = TextEditingController();
  final _leafCtrl = TextEditingController();
  final _mediumCtrl = TextEditingController();
  final _careCtrl = TextEditingController();

  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _hydrateOnce(context.read<AdminProductFormCubit>().state.editingProduct);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _weightCtrl.dispose();
    _potSizeCtrl.dispose();
    _leafCtrl.dispose();
    _mediumCtrl.dispose();
    _careCtrl.dispose();
    super.dispose();
  }

  void _hydrateOnce(AdminProduct? product) {
    if (_hydrated || product == null) {
      return;
    }
    _hydrated = true;
    _nameCtrl.text = product.name;
    _descCtrl.text = product.description;
    _priceCtrl.text = product.price.toString();
    _stockCtrl.text = product.stock.toString();
    _weightCtrl.text = product.weightGrams.toString();
    _potSizeCtrl.text = product.potSize ?? '';
    _leafCtrl.text = product.leafCondition ?? '';
    _mediumCtrl.text = product.growingMedium ?? '';
    _careCtrl.text = product.careTips ?? '';
  }

  Future<void> _handlePickImage(PickedImageOrigin origin) async {
    final picked = await widget.imagePickerService.pickImage(origin);
    if (picked != null && mounted) {
      await context.read<AdminProductFormCubit>().uploadImage(
            filePath: picked.path,
            fileName: picked.name,
            sizeBytes: picked.sizeBytes,
          );
    }
  }

  void _handleSubmit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    context.read<AdminProductFormCubit>().submit(
          name: _nameCtrl.text,
          description: _descCtrl.text,
          price: int.parse(_priceCtrl.text.trim()),
          stock: int.parse(_stockCtrl.text.trim()),
          weightGrams: int.parse(_weightCtrl.text.trim()),
          potSize: _potSizeCtrl.text,
          leafCondition: _leafCtrl.text,
          growingMedium: _mediumCtrl.text,
          careTips: _careCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AdminProductFormCubit, AdminProductFormState>(
      listenWhen: (prev, curr) =>
          (prev.editingProduct == null && curr.editingProduct != null) ||
          (prev.savedProduct == null && curr.savedProduct != null),
      listener: (context, state) {
        if (state.editingProduct != null) {
          _hydrateOnce(state.editingProduct);
        }
        if (state.savedProduct != null) {
          widget.onSaved();
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: () {
                if (widget.onBack != null) {
                  widget.onBack!(state.hasImageMutation);
                } else {
                  Navigator.of(context).maybePop(state.hasImageMutation);
                }
              },
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(widget.isEditMode ? 'Ubah Produk' : 'Tambah Produk'),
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

  Widget _buildBody(BuildContext context, AdminProductFormState state) {
    if (state.isLoadingInitial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.initialFailure != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.initialFailure!.message,
                style: AppTypography.body.copyWith(color: AppColors.stateDanger),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () {
                  final cubit = context.read<AdminProductFormCubit>();
                  if (widget.isEditMode && widget.editProductId != null) {
                    cubit.initializeEdit(widget.editProductId!);
                  } else {
                    cubit.initializeCreate();
                  }
                },
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return AdminProductFormFields(
      formKey: _formKey,
      state: state,
      isEditMode: widget.isEditMode,
      nameCtrl: _nameCtrl,
      descCtrl: _descCtrl,
      priceCtrl: _priceCtrl,
      stockCtrl: _stockCtrl,
      weightCtrl: _weightCtrl,
      potSizeCtrl: _potSizeCtrl,
      leafCtrl: _leafCtrl,
      mediumCtrl: _mediumCtrl,
      careCtrl: _careCtrl,
      onPickImage: _handlePickImage,
      onSubmit: _handleSubmit,
    );
  }
}
