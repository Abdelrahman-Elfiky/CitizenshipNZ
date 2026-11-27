import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/site.dart';
import '../models/content.dart';

/// Where a link found in site content leads: an in-app route or an external URL.
sealed class LinkTarget {
  const LinkTarget();
}

class RouteTarget extends LinkTarget {
  const RouteTarget(this.path, {this.isTab = false});
  final String path;
  final bool isTab;
}

class ExternalTarget extends LinkTarget {
  const ExternalTarget(this.url);
  final String url;
}

const _tabs = {'/dashboard', '/history', '/planner', '/learn', '/profile'};

LinkTarget resolveLink(String href, AppContent content) {
  if (RegExp(r'^https?://', caseSensitive: false).hasMatch(href)) {
    if (href.startsWith(Site.baseUrl)) {
      final rest = href.substring(Site.baseUrl.length);
      return resolveLink(rest.isEmpty ? '/' : rest, content);
    }
    return ExternalTarget(href);
  }
  if (href.startsWith('mailto:') || href.startsWith('tel:')) {
    return ExternalTarget(href);
  }
  final path = href.split('#').first.split('?').first;
  if (path.isEmpty || path == '/') {
    return const RouteTarget('/dashboard', isTab: true);
  }
  final clean = path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  switch (clean) {
    case '/checklist':
      return const RouteTarget('/checklist');
    case '/faq':
      return const RouteTarget('/faq');
    case '/about':
      return const RouteTarget('/about');
    case '/privacy':
      return const RouteTarget('/privacy');
    case '/terms':
      return const RouteTarget('/terms');
    case '/helpful-links':
      return const RouteTarget('/links');
    case '/updates':
      return const RouteTarget('/updates');
    case '/guides':
      return const RouteTarget('/guides');
    case '/citizenship-test':
      return const RouteTarget('/test-info');
  }
  if (clean.startsWith('/citizenship-test/practice')) {
    return const RouteTarget('/practice');
  }
  final g = RegExp(r'^/guides/([^/]+)$').firstMatch(clean);
  if (g != null && content.guide(g[1]!) != null) {
    return RouteTarget('/guides/${g[1]}');
  }
  final u = RegExp(r'^/updates/([^/]+)$').firstMatch(clean);
  if (u != null && content.update(u[1]!) != null) {
    return RouteTarget('/updates/${u[1]}');
  }
  // Pages that exist on the website but not in the app (e.g. test topic study pages) open on the web.
  return ExternalTarget(
      '${Site.baseUrl}${href.startsWith('/') ? href : '/$href'}');
}

Future<bool> openExternal(String url) async {
  try {
    return await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Follows a content link: navigates in-app or opens the browser.
Future<void> followLink(
    BuildContext context, String href, AppContent content) async {
  final t = resolveLink(href, content);
  switch (t) {
    case RouteTarget(:final path, :final isTab):
      if (isTab || _tabs.contains(path)) {
        context.go(path);
      } else {
        context.push(path);
      }
    case ExternalTarget(:final url):
      final ok = await openExternal(url);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open the link.')));
      }
  }
}
