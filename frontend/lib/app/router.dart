import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/app/navigation_service.dart';
import 'package:boundingbox/screens/admin_screen.dart';
import 'package:boundingbox/screens/admin_stats_screen.dart';
import 'package:boundingbox/screens/admin_user_detail_screen.dart';
import 'package:boundingbox/screens/admin_user_list_screen.dart';
import 'package:boundingbox/screens/blank_screen.dart';
import 'package:boundingbox/screens/login_screen.dart';
import 'package:boundingbox/screens/media_detail_screen.dart';
import 'package:boundingbox/screens/media_edit_screen.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:boundingbox/screens/media_upload_screen.dart';
import 'package:boundingbox/screens/register_screen.dart';
import 'package:boundingbox/screens/registration_detail_screen.dart';
import 'package:boundingbox/screens/registration_list_screen.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../screens/home_screen.dart';
import '../screens/detector_screen.dart';

final GoRouter router = GoRouter(
  navigatorKey: NavigationService.navigatorKey,
  initialLocation: '/login',
  redirect: (context, state) async {
    bool isToken = await ApiCore().isToken();
    if (!isToken && state.matchedLocation != '/register') {
      return '/login';
    }
    if (isToken && state.matchedLocation == '/login') {
      return '/';
    }
    if (state.matchedLocation == '/admin' && !await ApiCore().isAdmin()) {
      return '/';
    }
    return null;
  },
  errorBuilder: (context, state) {
    return BlankScreen(message: 'Strona ${state.uri} jest błędna.');
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(path: '/admin', builder: (context, state) => const AdminScreen()),
    GoRoute(
      path: '/admin/stats',
      builder: (context, state) => const AdminStatsScreen(),
    ),
    GoRoute(
      path: '/admin/users',
      builder: (context, state) => const AdminUserListScreen(),
    ),
    GoRoute(
      path: '/admin/users/:userId',
      builder: (context, state) => AdminUserDetailScreen(
        userId: int.parse(state.pathParameters['userId']!),
      ),
    ),
    GoRoute(
      path: '/admin/media/contents',
      builder: (context, state) => MediaListScreen(admin: true),
    ),
    GoRoute(
      path: '/admin/media/contents/:mediaId',
      builder: (context, state) => MediaDetailScreen(
        mediaId: int.parse(state.pathParameters['mediaId']!),
        admin: true,
      ),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/detector',
      builder: (context, state) => const DetectorScreen(),
    ),
    GoRoute(
      path: '/media/contents',
      builder: (context, state) =>
          MediaListScreen(admin: false, drawer: AppDrawer()),
    ),
    GoRoute(
      path: '/media/contents/:mediaId',
      builder: (context, state) => MediaDetailScreen(
        mediaId: int.parse(state.pathParameters['mediaId']!),
        admin: false,
      ),
    ),
    GoRoute(
      path: '/media/upload',
      builder: (context, state) => MediaUploadScreen(),
    ),
    GoRoute(
      path: '/media/edit/:mediaId',
      builder: (context, state) => MediaEditScreen(
        mediaId: int.parse(state.pathParameters['mediaId']!),
        api: ApiMedia(),
      ),
    ),
    GoRoute(
      path: '/registration/contents',
      builder: (context, state) => const RegistrationListScreen(),
    ),
    GoRoute(
      path: '/registration/contents/:registrationId',
      builder: (context, state) => RegistrationDetailScreen(
        registrationNumber: state.pathParameters['registrationId']!,
      ),
    ),
  ],
);
