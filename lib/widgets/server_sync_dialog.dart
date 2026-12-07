import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../config/theme.dart';
import '../providers/catalog_provider.dart';
import '../services/cart_activity_service.dart';
import '../services/enquiry_service.dart';
import '../services/session_service_local.dart';
import '../services/sync_client.dart';

/// Pulls latest catalog, users, enquiries, and cart activity from the PC sync server.
Future<bool> syncAllServices(BuildContext context) async {
  final catalog = context.read<CatalogProvider>();
  final session = context.read<SessionService>();
  final enquiry = context.read<EnquiryService>();
  final activity = context.read<CartActivityService>();

  final results = await Future.wait<dynamic>([
    catalog.refresh(),
    session.syncFromServer(),
    enquiry.syncFromServer(),
    activity.syncFromServer(),
  ]);
  return results.isNotEmpty && SyncClient.instance.isConnected;
}

/// Dialog for configuring and testing the PC ngrok sync server URL on mobile/web.
Future<void> showServerSyncDialog(BuildContext context) async {
  final sync = SyncClient.instance;
  await sync.load();
  if (!context.mounted) return;

  final ctrl = TextEditingController(text: sync.serverUrl);
  String? statusMsg;
  bool isError = false;
  bool busy = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        Future<void> connect() async {
          final raw = ctrl.text.trim();
          if (raw.isEmpty) {
            setDialogState(() {
              isError = true;
              statusMsg = 'Paste your ngrok URL (e.g. https://xxxx.ngrok-free.app)';
            });
            return;
          }
          setDialogState(() {
            busy = true;
            statusMsg = null;
          });
          final health = await sync.connectAndSave(raw);
          if (!ctx.mounted) return;
          if (health == null) {
            setDialogState(() {
              busy = false;
              isError = true;
              statusMsg = sync.lastError ?? 'Could not connect. Check ngrok on your PC.';
            });
            return;
          }
          await syncAllServices(context);
          if (!ctx.mounted) return;
          final productsCount = context.read<CatalogProvider>().products.length;
          setDialogState(() {
            busy = false;
            isError = false;
            statusMsg = 'Connected! $productsCount products synced.';
          });
        }

        return AlertDialog(
          backgroundColor: AppTheme.surfaceWhite,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            const Icon(Icons.sync_outlined, color: AppTheme.primaryGold),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'PC Sync Server (ngrok)',
                style: GoogleFonts.playfairDisplay(fontSize: 19, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kIsWeb
                      ? 'Web automatically syncs with this host. You can also point to another PC ngrok URL below:'
                      : 'Run ./start-phone.sh on your PC and paste the https://... ngrok Forwarding URL here to sync products, users, and enquiries:',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMedium, height: 1.4),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  enabled: !busy,
                  keyboardType: TextInputType.url,
                  style: GoogleFonts.inter(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Server / ngrok URL',
                    hintText: 'https://xxxx.ngrok-free.app',
                    prefixIcon: const Icon(Icons.link, color: AppTheme.primaryGold),
                    suffixIcon: ctrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: busy ? null : () => setDialogState(() => ctrl.clear()),
                          )
                        : null,
                  ),
                ),
                if (statusMsg != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (isError ? AppTheme.errorRed : AppTheme.accentEmerald)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusMsg!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: isError ? AppTheme.errorRed : AppTheme.accentEmerald,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (sync.isConfigured && !kIsWeb)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        await sync.clearServerUrl();
                        ctrl.clear();
                        if (ctx.mounted) {
                          setDialogState(() {
                            isError = false;
                            statusMsg = 'Disconnected (using local offline cache).';
                          });
                        }
                      },
                child: Text('Disconnect', style: GoogleFonts.inter(color: AppTheme.errorRed)),
              ),
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            ElevatedButton.icon(
              onPressed: busy ? null : connect,
              icon: busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.cloud_sync_outlined, size: 18),
              label: Text(busy ? 'Syncing...' : 'Connect & Sync'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGold,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ],
        );
      },
    ),
  );
  ctrl.dispose();
}
