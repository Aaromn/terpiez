import 'model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';

class DateGetter extends StatefulWidget {
  const DateGetter({super.key});

  @override
  State<DateGetter> createState() => _DateGetter();
}

class _DateGetter extends State<DateGetter> {
  late Future<int> daysActive;

  @override
  void initState() {
    super.initState();
    daysActive = calculateDaysActive();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: daysActive,
      builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
        if (snapshot.hasData) {
          return Text(
            "Days active: ${snapshot.data}",
            style: TextStyle(fontSize: 20),
          );
        } else if (snapshot.hasError) {
          return Text("Days active: Error", style: TextStyle(fontSize: 20));
        } else {
          return Text(
            "Days active: Waiting...",
            style: TextStyle(fontSize: 20),
          );
        }
      },
    );
  }
}

class IdGetter extends StatefulWidget {
  const IdGetter({super.key});

  @override
  State<IdGetter> createState() => _IdGetter();
}

class _IdGetter extends State<IdGetter> {
  late Future<String> userId;

  @override
  void initState() {
    super.initState();
    userId = createUser();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: userId,
      builder: (BuildContext context, AsyncSnapshot<String> snapshot) {
        if (snapshot.hasData) {
          return Text(
            "User ID: ${snapshot.data}",
            style: TextStyle(fontSize: 16),
          );
        } else if (snapshot.hasError) {
          return Text("User ID: Error", style: TextStyle(fontSize: 16));
        } else {
          return Text("User ID: Waiting...", style: TextStyle(fontSize: 16));
        }
      },
    );
  }
}

// class Credintials extends StatefulWidget {
//   const Credintials({super.key});

//   @override
//   State<Credintials> createState() => _Credintials();
// }

// class _Credintials extends State<Credintials> {
//   final security = SecurityService();
//   late Future<bool> cred;
//   final _usernameController = TextEditingController();
//   final _passwordController = TextEditingController();

//   @override
//   void initState(){
//     super.initState();
//     cred = security.hasCredentials();
//   }

//   void _showLoginDialog() {
//   showDialog(
//     context: context,
//     barrierDismissible: false, // Prevents closing by clicking outside
//     builder: (BuildContext context) {
//       return AlertDialog(
//         title: const Text('Enter credentials for redis:'),
//         content: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             TextField(
//               controller: _usernameController,
//               decoration: const InputDecoration(labelText: 'Username'),
//             ),
//             TextField(
//               controller: _passwordController,
//               obscureText: true,
//               decoration: const InputDecoration(labelText: 'Password'),
//             ),
//           ],
//         ),
//         actions: [
//           ElevatedButton(
//             onPressed: () async {
//               bool success = await redisConnect(_usernameController.text, _passwordController.text);

//               if (!mounted) return;

//               if (success) {
//                 await security.saveCredentials(_usernameController.text, _passwordController.text);
//                 Navigator.pop(context);
//               }
//               else{
//                 ScaffoldMessenger.of(context).showSnackBar(
//                   const SnackBar(content: Text("Failed to connect to Redis. Check credentials.")),
//                 );
//               }
//             },
//             child: const Text('Submit'),
//           ),
//         ],
//       );
//     },
//   );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return FutureBuilder<bool>(
//       future: cred,
//       builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
//         if (snapshot.hasData) {
//           return _showLoginDialog();
//         } else if (snapshot.hasError) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text("Error in using SecurityService class.")),
//           );
//         } else {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text("Error in using ecurityService class.")),
//           );
//         }
//       },
//     );
//   }

// }

class Stats extends StatefulWidget {
  const Stats({super.key});

  @override
  State<Stats> createState() => _Stats();
}

class _Stats extends State<Stats> {
  @override
  void initState() {
    super.initState();
    requestNotificationPermission();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CounterModel>(
      builder: (context, state, child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 0,
        children: [
          Center(child: Text("Statistics", style: TextStyle(fontSize: 40))),

          Padding(
            padding: EdgeInsets.all(10),
            child: Text(
              "Terpiez found: ${state.count}",
              style: TextStyle(fontSize: 20),
            ),
          ),

          //ListenableBuilder(
          //  listenable: counterNotifier,
          //  builder: (BuildContext context, Widget? child) {
          //    return Padding(
          //      padding: EdgeInsets.all(10),
          //      child: Text("
          // found: ${counterNotifier.count}", style: TextStyle(fontSize: 20))
          //    );
          //  },
          //),
          Padding(
            padding: EdgeInsets.all(10),
            child: DateGetter(key: ValueKey("date-${state.revision}")),
          ),

          Expanded(
            child: Center(
              child: IdGetter(key: ValueKey("id-${state.revision}")),
            ),
          ),
        ],
      ),
    );
  }
}
