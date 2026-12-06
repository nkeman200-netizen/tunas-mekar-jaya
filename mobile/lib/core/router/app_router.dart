import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:tunas_mekar_jaya/core/router/app_routes.dart';
import 'package:tunas_mekar_jaya/core/router/go_router_refresh_stream.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_form_page.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/pages/address_list_page.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_repository.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/auth_session_state.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/login_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/register_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/change_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/login_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/register_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/reset_password_page.dart';
import 'package:tunas_mekar_jaya/features/auth/presentation/pages/splash_page.dart';
import 'package:tunas_mekar_jaya/features/health/domain/health_repository.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/cubit/health_check_cubit.dart';
import 'package:tunas_mekar_jaya/features/health/presentation/pages/health_check_page.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/pages/help_center_page.dart';
import 'package:tunas_mekar_jaya/features/profile/domain/profile_repository.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/cubit/edit_profile_cubit.dart';
import 'package:tunas_mekar_jaya/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/admin_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/pages/customer_shell_page.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/account_tab_view.dart';
import 'package:tunas_mekar_jaya/features/shell/presentation/widgets/shell_placeholder_view.dart';

/// Konfigurasi GoRouter terpusat dengan RBAC Guard, Etalase 4 Tab, & Mode Admin.
class AppRouter {
  const AppRouter._();

  static const Set<String> _authPaths = {
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
    AppRoutes.resetPassword,
  };

  static bool _isCustomerProtectedPath(String location) {
    return location == AppRoutes.cart ||
        location == AppRoutes.notifications ||
        location.startsWith('${AppRoutes.account}/');
  }

  static GoRouter create({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    required HealthRepository healthRepository,
    required ProfileRepository profileRepository,
    required AddressRepository addressRepository,
    required HelpRepository helpRepository,
    required UrlLauncherService urlLauncherService,
    required GoRouterRefreshStream refreshListenable,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    String? initialLocation,
  }) {
    return GoRouter(
      initialLocation: initialLocation ?? AppRoutes.root,
      refreshListenable: refreshListenable,
      redirect: (context, state) => _guardRedirect(
        sessionState: authSessionCubit.state,
        state: state,
      ),
      errorBuilder: (context, state) => _NotFoundPage(
        onBackHome: () => context.go(AppRoutes.home),
      ),
      routes: [
        GoRoute(
          path: AppRoutes.root,
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: AppRoutes.splash,
          builder: (_, _) => const SplashPage(),
        ),
        GoRoute(
          path: AppRoutes.diagnosticsHealth,
          builder: (_, _) => BlocProvider<HealthCheckCubit>(
            create: (_) => HealthCheckCubit(healthRepository),
            child: const HealthCheckPage(),
          ),
        ),
        ..._buildAuthRoutes(
          authSessionCubit: authSessionCubit,
          authRepository: authRepository,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
        _buildCustomerShellRoute(authSessionCubit),
        ..._buildProfileAddressHelpRoutes(
          authSessionCubit: authSessionCubit,
          profileRepository: profileRepository,
          addressRepository: addressRepository,
          helpRepository: helpRepository,
          urlLauncherService: urlLauncherService,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
        GoRoute(
          path: AppRoutes.accountChangePassword,
          builder: (context, _) => _buildChangePasswordScreen(
            context: context,
            authRepository: authRepository,
            scaffoldMessengerKey: scaffoldMessengerKey,
            fallbackRoute: AppRoutes.account,
          ),
        ),
        GoRoute(
          path: AppRoutes.cart,
          builder: (context, _) => _SecondaryCustomerPage(
            title: 'Keranjang Belanja',
            icon: Icons.shopping_bag_outlined,
            heading: 'Keranjang Belanja Masih Kosong',
            subtitle: 'Tambahkan tanaman hias atau perlengkapan berkebun dari katalog kami.',
            onBack: () => context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
        ),
        GoRoute(
          path: AppRoutes.notifications,
          builder: (context, _) => _SecondaryCustomerPage(
            title: 'Notifikasi',
            icon: Icons.notifications_outlined,
            heading: 'Belum Ada Notifikasi',
            subtitle: 'Pembaruan status pesanan dan informasi pengiriman akan muncul di sini.',
            onBack: () => context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
        ),
        ..._buildAdminRoutes(
          authSessionCubit: authSessionCubit,
          authRepository: authRepository,
          scaffoldMessengerKey: scaffoldMessengerKey,
        ),
      ],
    );
  }

  static bool _isAdminPath(String location) {
    return location == AppRoutes.admin ||
        location.startsWith('${AppRoutes.admin}/');
  }

  static String? _guardRedirect({
    required AuthSessionState sessionState,
    required GoRouterState state,
  }) {
    final rawLocation = state.matchedLocation;
    final location = rawLocation.length > 1 && rawLocation.endsWith('/')
        ? rawLocation.substring(0, rawLocation.length - 1)
        : rawLocation;
    if (state.error != null || location == AppRoutes.diagnosticsHealth) {
      return null;
    }
    if (location == AppRoutes.root) {
      return AppRoutes.splash;
    }

    if (sessionState is AuthSessionBootstrapping) {
      return location == AppRoutes.splash
          ? null
          : AppRoutes.splashWithRedirect(location);
    }

    if (sessionState is AuthSessionGuest) {
      if (location == AppRoutes.splash) {
        return sanitizeCustomerRedirect(state.uri.queryParameters['redirect']);
      }
      if (_isCustomerProtectedPath(location)) {
        return AppRoutes.loginWithRedirect(location);
      }
      if (_isAdminPath(location)) {
        return AppRoutes.login;
      }
      return null;
    }

    if (sessionState is AuthSessionAuthenticated) {
      final user = sessionState.user;
      if (user.isAdmin) {
        if (!_isAdminPath(location)) {
          return AppRoutes.admin;
        }
        if (user.role == AuthUserRole.staff &&
            location.startsWith(AppRoutes.adminOwnerPrefix)) {
          return AppRoutes.admin;
        }
        return null;
      }

      if (location == AppRoutes.splash || _authPaths.contains(location)) {
        return sanitizeCustomerRedirect(state.uri.queryParameters['redirect']);
      }
      if (_isAdminPath(location)) {
        return AppRoutes.home;
      }
    }

    return null;
  }

  static List<RouteBase> _buildProfileAddressHelpRoutes({
    required AuthSessionCubit authSessionCubit,
    required ProfileRepository profileRepository,
    required AddressRepository addressRepository,
    required HelpRepository helpRepository,
    required UrlLauncherService urlLauncherService,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    return [
      GoRoute(
        path: AppRoutes.help,
        builder: (context, _) => BlocProvider<HelpCubit>(
          create: (_) => HelpCubit(helpRepository)..loadStoreHelp(),
          child: HelpCenterPage(
            urlLauncherService: urlLauncherService,
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountEditProfile,
        builder: (context, _) {
          final session = context.read<AuthSessionCubit>().state;
          if (session is! AuthSessionAuthenticated) {
            return const SizedBox.shrink();
          }
          return BlocProvider<EditProfileCubit>(
            create: (_) => EditProfileCubit(profileRepository),
            child: EditProfilePage(
              initialUser: session.user,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.account),
              onSuccess: (updatedUser) {
                authSessionCubit.updateAuthenticatedUser(updatedUser);
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(
                    content: Text('Profil berhasil diperbarui.'),
                  ),
                );
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.account);
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.accountAddresses,
        builder: (_, _) => BlocProvider<AddressListCubit>(
          create: (_) => AddressListCubit(addressRepository)..loadAddresses(),
          child: Builder(
            builder: (innerContext) => AddressListPage(
              onBack: () => innerContext.canPop()
                  ? innerContext.pop()
                  : innerContext.go(AppRoutes.account),
              onAddAddress: () async {
                final changed = await innerContext.push<bool>(
                  AppRoutes.accountAddressesNew,
                );
                if (changed == true && innerContext.mounted) {
                  await innerContext.read<AddressListCubit>().loadAddresses();
                }
              },
              onEditAddress: (address) async {
                final changed = await innerContext.push<bool>(
                  AppRoutes.accountAddressEditPath(address.id),
                  extra: address,
                );
                if (changed == true && innerContext.mounted) {
                  await innerContext.read<AddressListCubit>().loadAddresses();
                }
              },
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountAddressesNew,
        builder: (context, _) => BlocProvider<AddressFormCubit>(
          create: (_) =>
              AddressFormCubit(addressRepository)..initializeCreate(),
          child: AddressFormPage(
            isEditMode: false,
            onBack: () => context.canPop()
                ? context.pop(false)
                : context.go(AppRoutes.accountAddresses),
            onSaved: () {
              scaffoldMessengerKey?.currentState?.showSnackBar(
                const SnackBar(content: Text('Alamat berhasil disimpan.')),
              );
              if (context.canPop()) {
                context.pop(true);
              } else {
                context.go(AppRoutes.accountAddresses);
              }
            },
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountAddressEdit,
        builder: (context, state) {
          final addressId = int.tryParse(state.pathParameters['id'] ?? '');
          if (addressId == null || addressId <= 0) {
            return _NotFoundPage(
              onBackHome: () => context.go(AppRoutes.accountAddresses),
            );
          }
          final initialAddress =
              state.extra is UserAddress ? state.extra! as UserAddress : null;
          return BlocProvider<AddressFormCubit>(
            create: (_) => AddressFormCubit(addressRepository)
              ..initializeEdit(
                addressId: addressId,
                initialAddress: initialAddress,
              ),
            child: AddressFormPage(
              isEditMode: true,
              editAddressId: addressId,
              onBack: () => context.canPop()
                  ? context.pop(false)
                  : context.go(AppRoutes.accountAddresses),
              onSaved: () {
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(content: Text('Alamat berhasil diperbarui.')),
                );
                if (context.canPop()) {
                  context.pop(true);
                } else {
                  context.go(AppRoutes.accountAddresses);
                }
              },
            ),
          );
        },
      ),
    ];
  }

  static List<RouteBase> _buildAuthRoutes({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    return [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) {
          final rawRedirect = state.uri.queryParameters['redirect'];
          return BlocProvider<LoginCubit>(
            create: (_) => LoginCubit(authRepository),
            child: LoginPage(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onForgotPassword: () => context.push(AppRoutes.forgotPassword),
              onRegister: () =>
                  context.go(AppRoutes.registerWithRedirect(rawRedirect)),
              onLoginSuccess: (user) {
                authSessionCubit.onAuthenticated(user);
                if (user.isAdmin) {
                  context.go(AppRoutes.admin);
                  return;
                }
                context.go(sanitizeCustomerRedirect(rawRedirect));
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) {
          final rawRedirect = state.uri.queryParameters['redirect'];
          return BlocProvider<RegisterCubit>(
            create: (_) => RegisterCubit(authRepository),
            child: RegisterPage(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onLogin: () =>
                  context.go(AppRoutes.loginWithRedirect(rawRedirect)),
              onRegisterSuccess: (user) {
                authSessionCubit.onAuthenticated(user);
                context.go(sanitizeCustomerRedirect(rawRedirect));
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, _) => BlocProvider<ForgotPasswordCubit>(
          create: (_) => ForgotPasswordCubit(authRepository),
          child: ForgotPasswordPage(
            onOtpSent: (email) => context.push(
              AppRoutes.resetPassword,
              extra: ResetPasswordArgs(email: email, otpJustSent: true),
            ),
            onAlreadyHaveOtp: (email) => context.push(
              AppRoutes.resetPassword,
              extra: ResetPasswordArgs(email: email, otpJustSent: false),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) {
          final args = state.extra is ResetPasswordArgs
              ? state.extra as ResetPasswordArgs
              : const ResetPasswordArgs();
          return BlocProvider<ResetPasswordCubit>(
            create: (_) => ResetPasswordCubit(
              authRepository,
              otpJustSent: args.otpJustSent,
            ),
            child: ResetPasswordPage(
              initialEmail: args.email,
              onResetSuccess: () {
                scaffoldMessengerKey?.currentState?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Kata sandi berhasil diperbarui. Silakan masuk kembali.',
                    ),
                  ),
                );
                context.go(AppRoutes.login);
              },
            ),
          );
        },
      ),
    ];
  }

  static StatefulShellRoute _buildCustomerShellRoute(
    AuthSessionCubit authSessionCubit,
  ) {
    return StatefulShellRoute.indexedStack(
      builder: (context, _, navigationShell) => CustomerShellPage(
        currentIndex: navigationShell.currentIndex,
        onSelectTab: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        onOpenCart: () => context.push(AppRoutes.cart),
        onOpenNotifications: () => context.push(AppRoutes.notifications),
        onLogin: (fromPath) =>
            context.go(AppRoutes.loginWithRedirect(fromPath)),
        onRegister: (fromPath) =>
            context.go(AppRoutes.registerWithRedirect(fromPath)),
        onChangePassword: () => context.push(AppRoutes.accountChangePassword),
        onOpenHelp: () => context.push(AppRoutes.help),
        child: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, _) {
                final session = context.watch<AuthSessionCubit>().state;
                final greeting = session is AuthSessionAuthenticated
                    ? session.user.name
                    : null;
                return HomeCatalogPreviewBody(greetingName: greeting);
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.favorites,
              builder: (context, _) => ShellPlaceholderView(
                icon: Icons.favorite_border,
                title: 'Belum Ada Tanaman Favorit',
                subtitle:
                    'Daftar tanaman yang kamu simpan akan tampil di sini saat fitur katalog aktif.',
                actionLabel: 'Jelajahi Beranda',
                onAction: () => context.go(AppRoutes.home),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.orders,
              builder: (context, _) => ShellPlaceholderView(
                icon: Icons.receipt_long_outlined,
                title: 'Belum Ada Pesanan Aktif',
                subtitle:
                    'Riwayat transaksi dan pelacakan pengiriman akan tampil di sini setelah kamu berbelanja.',
                actionLabel: 'Jelajahi Beranda',
                onAction: () => context.go(AppRoutes.home),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.account,
              builder: (context, _) {
                final session = context.watch<AuthSessionCubit>().state;
                if (session is AuthSessionAuthenticated) {
                  return AccountTabView(
                    user: session.user,
                    onEditProfile: () =>
                        context.push(AppRoutes.accountEditProfile),
                    onAddresses: () => context.push(AppRoutes.accountAddresses),
                    onHelp: () => context.push(AppRoutes.help),
                    onChangePassword: () =>
                        context.push(AppRoutes.accountChangePassword),
                    onLogout: authSessionCubit.logout,
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ],
    );
  }

  static List<RouteBase> _buildAdminRoutes({
    required AuthSessionCubit authSessionCubit,
    required AuthRepository authRepository,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
  }) {
    const adminPaths = [
      AppRoutes.admin,
      AppRoutes.adminCatalog,
      AppRoutes.adminOrders,
      AppRoutes.adminReviews,
      AppRoutes.adminOwnerCancellations,
      AppRoutes.adminOwnerVouchers,
      AppRoutes.adminOwnerStaff,
      AppRoutes.adminOwnerSettings,
      AppRoutes.adminOwnerReports,
    ];

    return [
      for (final path in adminPaths)
        GoRoute(
          path: path,
          builder: (context, state) {
            final session = context.watch<AuthSessionCubit>().state;
            if (session is! AuthSessionAuthenticated) {
              return const SizedBox.shrink();
            }
            return AdminShellPage(
              user: session.user,
              currentPath: state.matchedLocation,
              onSelectModule: (target) => context.go(target),
              onChangePassword: () =>
                  context.push(AppRoutes.adminChangePassword),
              onLogout: authSessionCubit.logout,
            );
          },
        ),
      GoRoute(
        path: AppRoutes.adminChangePassword,
        builder: (context, _) => _buildChangePasswordScreen(
          context: context,
          authRepository: authRepository,
          scaffoldMessengerKey: scaffoldMessengerKey,
          fallbackRoute: AppRoutes.admin,
        ),
      ),
    ];
  }

  static Widget _buildChangePasswordScreen({
    required BuildContext context,
    required AuthRepository authRepository,
    required GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    required String fallbackRoute,
  }) {
    return BlocProvider<ChangePasswordCubit>(
      create: (_) => ChangePasswordCubit(authRepository),
      child: ChangePasswordPage(
        onSuccess: () {
          scaffoldMessengerKey?.currentState?.showSnackBar(
            const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
          );
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(fallbackRoute);
          }
        },
      ),
    );
  }
}

class _SecondaryCustomerPage extends StatelessWidget {
  const _SecondaryCustomerPage({
    required this.title,
    required this.icon,
    required this.heading,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final IconData icon;
  final String heading;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(title),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: ShellPlaceholderView(
        icon: icon,
        title: heading,
        subtitle: subtitle,
      ),
    );
  }
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage({required this.onBackHome});

  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ShellPlaceholderView(
          icon: Icons.explore_off_outlined,
          title: 'Halaman Tidak Ditemukan',
          subtitle: 'Tautan yang kamu tuju tidak tersedia di aplikasi.',
          actionLabel: 'Kembali ke Beranda',
          onAction: onBackHome,
        ),
      ),
    );
  }
}
