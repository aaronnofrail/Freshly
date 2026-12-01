import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/auth_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/storage/freshly_database.dart';
import '../../core/storage/token_storage.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticated,
}

class AuthState {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final User? user;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    bool clearUser = false,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier({
    required AuthRepository authRepository,
    required TokenStorage tokenStorage,
    required FreshlyDatabase database,
  })  : _authRepo = authRepository,
        _storage = tokenStorage,
        _db = database,
        super(const AuthState());

  final AuthRepository _authRepo;
  final TokenStorage _storage;
  final FreshlyDatabase _db;

  Future<void> bootstrap() async {
    final accessToken = await _storage.getAccessToken();
    final cachedUser = await _storage.getCachedUser();

    if (accessToken == null || accessToken.isEmpty || cachedUser == null) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    // Restore session immediately so offline Android cold-start works.
    state = AuthState(
      status: AuthStatus.authenticated,
      user: cachedUser,
    );

    try {
      final freshUser = await _authRepo.getMe();
      await _storage.saveCachedUser(freshUser);
      state = state.copyWith(user: freshUser);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await handleSessionExpired();
      }
      // If network error, stay authenticated offline with cached user.
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final res = await _authRepo.login(email: email, password: password);
      await _persistAuth(res);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final res = await _authRepo.register(
        email: email,
        password: password,
        displayName: displayName,
      );
      await _persistAuth(res);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> loginWithGoogle({required String idToken}) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final res = await _authRepo.loginWithGoogle(idToken: idToken);
      await _persistAuth(res);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> updateProfile({required String displayName}) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final updated = await _authRepo.updateProfile(displayName: displayName);
      await _storage.saveCachedUser(updated);
      state = state.copyWith(user: updated, isSubmitting: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> deleteAccount({String? password, String? reason}) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _authRepo.deleteAccount(password: password, reason: reason);
      await _storage.clearSession();
      await _db.clearAllUserData();
      state = const AuthState(status: AuthStatus.unauthenticated);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    }
  }

  Future<void> logout({bool revokeAll = false}) async {
    final refreshToken = await _storage.getRefreshToken();
    try {
      await _authRepo.logout(refreshToken: refreshToken, revokeAll: revokeAll);
    } catch (_) {
      // Clear local session regardless of network reachability.
    }
    await _storage.clearSession();
    await _db.clearAllUserData();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> handleSessionExpired() async {
    await _storage.clearSession();
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      errorMessage: 'Your session expired. Please sign in again.',
    );
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> _persistAuth(AuthResponse res) async {
    await _storage.saveTokens(
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
    );
    await _storage.saveCachedUser(res.user);
    state = AuthState(
      status: AuthStatus.authenticated,
      user: res.user,
      isSubmitting: false,
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final notifier = AuthNotifier(
    authRepository: ref.watch(authRepositoryProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
    database: ref.watch(freshlyDatabaseProvider),
  );
  ref.watch(sessionExpirationBridgeProvider).onSessionExpired =
      notifier.handleSessionExpired;
  return notifier;
});
