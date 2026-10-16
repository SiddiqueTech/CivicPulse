import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../citizen/category_screen.dart';

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({super.key});

  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen> {
  int selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F9),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: AppTheme.deepTeal,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 25),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Good morning,', style: TextStyle(color: Colors.white70, fontSize: 10)),
                        SizedBox(height: 4),
                        Text('Muhammad Siddique', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
                        SizedBox(height: 5),
                        Row(children: [
                          Icon(Icons.location_on_outlined, size: 12, color: Colors.white70),
                          SizedBox(width: 3),
                          Text('Sahiwal, Punjab', style: TextStyle(color: Colors.white70, fontSize: 10)),
                        ]),
                      ])),
                      Container(
                        width: 35, height: 35,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white30)),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.notifications_none_rounded, size: 19, color: Colors.white),
                          onPressed: () => _message('Notifications screen will be added later.'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryScreen())),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(color: AppTheme.tealLight, borderRadius: BorderRadius.circular(12)),
                    child: const Row(children: [
                      Icon(Icons.camera_alt_outlined, color: Colors.white, size: 24),
                      SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Report an issue', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        SizedBox(height: 3),
                        Text('Help improve your neighborhood', style: TextStyle(color: Colors.white70, fontSize: 9)),
                      ])),
                      Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 17),
                    ]),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: const [
                  Expanded(child: _StatCard(number: '12', label: 'Reported', color: AppTheme.ink)),
                  SizedBox(width: 7),
                  Expanded(child: _StatCard(number: '5', label: 'Active', color: AppTheme.orange)),
                  SizedBox(width: 7),
                  Expanded(child: _StatCard(number: '7', label: 'Resolved', color: AppTheme.green)),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 1, 18, 8),
              child: Row(children: [
                const Expanded(child: Text('Recent reports', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.ink))),
                TextButton(onPressed: () => _message('Your reports screen will be added later.'),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('View all', style: TextStyle(fontSize: 9, color: AppTheme.teal))),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                children: const [
                  _ReportCard(icon: Icons.lightbulb_outline, title: 'Street light not working', id: 'CP1042 · Park entrance, Sahiwal', when: 'Just now', status: 'Reported', statusColor: AppTheme.orange),
                  SizedBox(height: 7),
                  _ReportCard(icon: Icons.add_road, title: 'Pothole on main road', id: 'CP1041 · High Street, Sahiwal', when: 'Yesterday', status: 'Assigned', statusColor: AppTheme.tealLight),
                  SizedBox(height: 7),
                  _ReportCard(icon: Icons.water_drop_outlined, title: 'Water leakage near market', id: 'CP1040 · Central Market, Sahiwal', when: '12 Jun', status: 'In progress', statusColor: AppTheme.orange),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedTab,
        onTap: (index) {
          setState(() => selectedTab = index);
          if (index != 0) _message('${['Home', 'Explore', 'My Reports', 'Notifications', 'Profile'][index]} screen will be added later.');
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppTheme.deepTeal,
        unselectedItemColor: AppTheme.muted,
        selectedFontSize: 9,
        unselectedFontSize: 9,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined, size: 19), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.map_outlined, size: 19), label: 'Explore'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt_rounded, size: 19), label: 'My Reports'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications_none, size: 19), label: 'Notifications'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline, size: 19), label: 'Profile'),
        ],
      ),
    );
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _StatCard extends StatelessWidget {
  final String number;
  final String label;
  final Color color;
  const _StatCard({required this.number, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppTheme.border), borderRadius: BorderRadius.circular(11)),
    child: Column(children: [
      Text(number, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(fontSize: 8, color: AppTheme.muted)),
    ]),
  );
}

class _ReportCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String id;
  final String when;
  final String status;
  final Color statusColor;
  const _ReportCard({required this.icon, required this.title, required this.id, required this.when, required this.status, required this.statusColor});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppTheme.border), borderRadius: BorderRadius.circular(11)),
    child: Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: AppTheme.paleMint, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: AppTheme.teal, size: 19)),
      const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.ink)),
        const SizedBox(height: 4),
        Text(id, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 8, color: AppTheme.muted)),
        const SizedBox(height: 4),
        Text(when, style: const TextStyle(fontSize: 8, color: AppTheme.muted)),
      ])),
      const SizedBox(width: 4),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(color: statusColor.withValues(alpha: .12), borderRadius: BorderRadius.circular(5)),
          child: Text(status, style: TextStyle(fontSize: 7, color: statusColor, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 6),
        const Icon(Icons.arrow_forward_ios_rounded, size: 11, color: AppTheme.muted),
      ]),
    ]),
  );
}
