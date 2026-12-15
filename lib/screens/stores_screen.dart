import 'package:flutter/material.dart';

import '../models/store.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'product_list_screen.dart';

/// Public store discovery — approved marketplace stores.
class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key});

  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  late Future<List<StoreProfile>> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.instance.fetchStores();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stores')),
      body: FutureBuilder<List<StoreProfile>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primaryLight));
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: ErrorStateCard(
                message: '${snapshot.error}',
                onRetry: () => setState(
                    () => _future = ApiService.instance.fetchStores()),
              ),
            );
          }
          final stores = snapshot.data ?? const <StoreProfile>[];
          if (stores.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyStateCard(
                icon: Icons.storefront_outlined,
                title: 'No stores yet',
                subtitle: 'Approved seller stores will appear here.',
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: stores.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final store = stores[index];
              return Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductListScreen(
                        storeId: store.id,
                        title: store.name,
                      ),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.25),
                          backgroundImage: store.logoUrl != null
                              ? NetworkImage(store.logoUrl!)
                              : null,
                          child: store.logoUrl == null
                              ? Text(
                                  store.name.isNotEmpty
                                      ? store.name[0].toUpperCase()
                                      : 'M',
                                  style: const TextStyle(
                                      color: AppColors.primaryLight,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800),
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(store.name,
                                  style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700)),
                              if (store.description.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(store.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13)),
                              ],
                              const SizedBox(height: 5),
                              Text(
                                '${store.productCount} products · @${store.slug}',
                                style: const TextStyle(
                                    color: AppColors.primaryLight,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
