import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/core/services/location_service.dart';
import 'package:presensi_face/features/admin/providers/admin_provider.dart';
import 'package:presensi_face/shared/models/work_location_model.dart';

/// Admin screen for managing geofence work locations.
class WorkLocationScreen extends ConsumerStatefulWidget {
  const WorkLocationScreen({super.key});

  @override
  ConsumerState<WorkLocationScreen> createState() => _WorkLocationScreenState();
}

class _WorkLocationScreenState extends ConsumerState<WorkLocationScreen> {
  @override
  Widget build(BuildContext context) {
    final locationsAsync = ref.watch(workLocationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lokasi Kerja'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddLocationDialog(),
        icon: const Icon(Icons.add_location),
        label: const Text('Tambah'),
      ),
      body: locationsAsync.when(
        data: (locations) {
          if (locations.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_off,
                    size: 64,
                    color: AppTheme.textSecondary.withOpacity(0.3),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Belum ada lokasi kerja',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tambahkan lokasi untuk mengaktifkan geofencing',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: locations.length,
            itemBuilder: (context, index) {
              return _buildLocationCard(locations[index]);
            },
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.accentCyan),
        ),
        error: (e, _) => Center(
          child: Text('Error: $e',
              style: const TextStyle(color: AppTheme.error)),
        ),
      ),
    );
  }

  Widget _buildLocationCard(WorkLocationModel location) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.accentCyan.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.location_on,
                    color: AppTheme.accentCyan,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${location.department ?? "Semua departemen"}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'delete') {
                      _confirmDelete(location);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 18, color: AppTheme.error),
                          SizedBox(width: 8),
                          Text('Hapus',
                              style: TextStyle(color: AppTheme.error)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryDark.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildCoordInfo('Lat', location.latitude.toStringAsFixed(6)),
                  Container(
                    width: 1,
                    height: 30,
                    color: AppTheme.primaryLight,
                  ),
                  _buildCoordInfo('Lng', location.longitude.toStringAsFixed(6)),
                  Container(
                    width: 1,
                    height: 30,
                    color: AppTheme.primaryLight,
                  ),
                  _buildCoordInfo('Radius', '${location.radiusMeters} m'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoordInfo(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.accentCyanLight,
          ),
        ),
      ],
    );
  }

  void _confirmDelete(WorkLocationModel location) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('Hapus Lokasi?',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${location.name}"?',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () async {
              await deleteWorkLocation(location.id);
              ref.invalidate(workLocationsProvider);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddLocationDialog() {
    final nameC = TextEditingController();
    final latC = TextEditingController();
    final lngC = TextEditingController();
    final radiusC = TextEditingController(text: '100');
    final deptC = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('Tambah Lokasi Kerja',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Nama Lokasi'),
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: latC,
                      decoration: const InputDecoration(labelText: 'Latitude'),
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: AppTheme.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: lngC,
                      decoration:
                          const InputDecoration(labelText: 'Longitude'),
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Use current GPS button
              TextButton.icon(
                onPressed: () async {
                  try {
                    final loc = LocationService();
                    final pos = await loc.getCurrentPosition();
                    latC.text = pos.latitude.toString();
                    lngC.text = pos.longitude.toString();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('GPS Error: $e'),
                        backgroundColor: AppTheme.error,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.my_location,
                    color: AppTheme.accentCyan, size: 18),
                label: const Text(
                  'Gunakan GPS Saat Ini',
                  style: TextStyle(color: AppTheme.accentCyan, fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: radiusC,
                decoration:
                    const InputDecoration(labelText: 'Radius (meter)'),
                keyboardType: TextInputType.number,
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: deptC,
                decoration: const InputDecoration(
                    labelText: 'Departemen (opsional)'),
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameC.text.isEmpty ||
                  latC.text.isEmpty ||
                  lngC.text.isEmpty) return;

              await createWorkLocation({
                'name': nameC.text,
                'latitude': double.tryParse(latC.text) ?? 0,
                'longitude': double.tryParse(lngC.text) ?? 0,
                'radius_meters': int.tryParse(radiusC.text) ?? 100,
                'department':
                    deptC.text.isEmpty ? null : deptC.text,
                'is_active': true,
              });

              ref.invalidate(workLocationsProvider);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}
