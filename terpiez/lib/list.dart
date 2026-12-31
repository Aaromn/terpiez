import 'dart:ui';

import 'package:latlong2/latlong.dart';
import 'package:latlong2/spline.dart';

import 'backgrounds.dart';
import 'dart:convert';

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';
import 'model.dart';

// class ListBugArguments {
//   final String title;
//   final IconData icon;

//   ListBugArguments(this.title, this.icon);
// }

// class ListBug extends StatelessWidget {
//   const ListBug({super.key});

//   @override
//   Widget build(BuildContext context){
//     final args = ModalRoute.of(context)!.settings.arguments as ListBugArguments;

//     return Scaffold(
//       appBar: AppBar(
//         title: Text(args.title),
//       ),
//       body: OscillatingBackground(
//         child: Center(
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.center,
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Hero(
//                 tag: args.icon,
//                 child: Icon(args.icon, size: 200,),
//               ),
//               Text (args.title, style: TextStyle(fontSize: 20)),
//             ],
//           ),
//         )
//       )
//     );
//   }
// }

// class MyListTab extends StatelessWidget {
//   const MyListTab({super.key});

//   @override
//   Widget build(BuildContext context){

//     final items = ['Bug', 'Plane'];
//     final icons = [Icons.bug_report, Icons.airplanemode_active,];
//     //final List<Function> funcs = [func1, func2];
//     return ListView.builder(
//       itemCount: items.length,
//       itemBuilder: (context, index) {
//         return ListTile(
//           title: Text(items[index]),
//           leading: Hero(
//             tag: icons[index],
//             child: Icon(icons[index]),
//           ), 
//           onTap: () {
//             Navigator.push(
//             context,
//             MaterialPageRoute(
//               builder: (context) => const ListBug(),
//               settings: RouteSettings(
//                 arguments: ListBugArguments('Bug', Icons.bug_report),
//               ),
//             ),);
//           },
//         );
//       },);
//   }
// }

// Arguments class updated to include count, description, stats, and caught locations.
class TerpDetailArguments {
  final String id;
  final String name;
  final int count;
  final String description;
  final Map<String, dynamic> stats;
  final List<dynamic> caughtLocations; // List of {'lat': 0.0, 'lon': 0.0}

  TerpDetailArguments({
    required this.id,
    required this.name,
    required this.count,
    required this.description,
    required this.stats,
    required this.caughtLocations,
  });
}

class TerpDetailView extends StatelessWidget {
  const TerpDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)!.settings.arguments as TerpDetailArguments;
    final provider = context.watch<TerpiezData>();
    final imagePath = provider.imageData[args.id];

    return Scaffold(
      appBar: AppBar(
        title: Text(args.name),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: OscillatingBackground(
        child: OrientationBuilder(
          builder: (context, orientation) {
            // Check if we are in Landscape or Portrait
            return orientation == Orientation.portrait
                ? _buildPortrait(context, args, imagePath)
                : _buildLandscape(context, args, imagePath);
          },
        ),
      ),
    );
  }

  Widget _buildPortrait(BuildContext context, TerpDetailArguments args, String? imagePath) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Expanded(
        child: Column(
          children: [
            _buildHeroImage(args.id, imagePath),
            const SizedBox(height: 16),
            Text(args.name, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _buildMapAndStats(args),
            const SizedBox(height: 16),
            _buildDescription(args.description),
            const SizedBox(height: 256),
          ],
        ),
      ), 
    );
  }

Widget _buildLandscape(BuildContext context, TerpDetailArguments args, String? imagePath) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Left Half: Image and Name
      Expanded(
        flex: 4, // Takes up 40% of widt
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeroImage(args.id, imagePath),
              Text(args.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      
      // Right Half: Stats and Description
      Expanded(
        flex: 2, // Takes up 60% of width
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMap(args, 150, 125), // Give the map room in landscape
              const Text("Stats", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              _buildStatsList(args.stats),
              const SizedBox(height: 64), // Padding at the bottom
            ],
          ),
        ),
      ),

      Expanded(
        flex: 4, // Takes up 60% of width
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDescription(args.description),
            ]
          ),
        )
      ),
    ],
  );
}


  Widget _buildHeroImage(String id, String? imagePath) {
    return Hero(
      tag: id,
      child: imagePath != null
          ? Image.file(File(imagePath), height: 250, fit: BoxFit.contain)
          : const Icon(Icons.image_not_supported, size: 150),
    );
  }

  Widget _buildMapAndStats(TerpDetailArguments args) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 150, height: 150, child: _buildMap(args, 125, 150)),
        const SizedBox(width: 16),
        Expanded(child: _buildStatsList(args.stats)),
      ],
    );
  }

  Widget _buildMap(TerpDetailArguments args, double height, double width) {
    return SizedBox(
      height: height,
      width: width,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: args.caughtLocations.isNotEmpty
              ? LatLng(args.caughtLocations[0]['lat'], args.caughtLocations[0]['lon'])
              : const LatLng(38.9869, -76.9426),
          initialZoom: 12,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'aaronespana812@gmail.com',
          ),
          MarkerLayer(
            markers: args.caughtLocations.map((location) {
              return Marker(
                point: LatLng(location['lat'], location['lon']),
                width: 30, height: 30,
                child: const Icon(Icons.location_on, color: Colors.red, size: 30),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsList(Map<String, dynamic> stats) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      itemBuilder: (context, index) {
        String key = stats.keys.elementAt(index);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("$key:", style: const TextStyle(fontWeight: FontWeight.w500)),
              Text("${stats[key]}"),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDescription(String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Description", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(description, style: const TextStyle(fontSize: 14, height: 1.4)),
      ],
    );
  }
}

class MyListTab extends StatelessWidget {
  const MyListTab({super.key});

  @override
  Widget build(BuildContext context) {
    // watch() ensures the ListView redraws when terpData changes.
    final provider = context.watch<TerpiezData>();
    final terpIds = provider.terpData.keys.toList();

    if (terpIds.isEmpty) {
      return const Center(child: Text("No Terpiez collected yet!"));
    }

    return ListView.builder(
      itemCount: terpIds.length,
      itemBuilder: (context, index) {
        final id = terpIds[index];
        final data = provider.terpData[id];
        final thumbPath = provider.thumbData[id];

        // The ListTile acts as a single entry in your list screen.
        return ListTile(
          leading: Hero(
            tag: id,
            child: thumbPath != null
                ? Image.file(File(thumbPath), width: 50, fit: BoxFit.cover)
                : const Icon(Icons.bug_report),
          ),
          title: Text(data['name'] ?? 'Unknown Terp'),
          subtitle: Text("ID: $id"),
          trailing: Text("Caught: ${data['count']}"),
          onTap: () {
            // Updated Navigator.push to include all the detailed species data.
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const TerpDetailView(),
                settings: RouteSettings(
                  arguments: TerpDetailArguments(
                    id: id,
                    name: data['name'] ?? 'Unknown',
                    count: data['count'],
                    description: data['description'] ?? 'No description available.',
                    stats: data['stats'] ?? {},
                    caughtLocations: data['cordinates'] ?? [],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}