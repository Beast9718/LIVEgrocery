import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_config.dart';
import 'screens/auth_screen.dart';
import 'screens/household_screen.dart';
import 'screens/grocery_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase only if configured
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Live Grocery List',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.deepPurpleAccent,
        colorScheme: const ColorScheme.dark(
          primary: Colors.deepPurpleAccent,
          secondary: Colors.purpleAccent,
          background: Color(0xFF0F0C20),
        ),
        useMaterial3: true,
        fontFamily: 'Inter',
      ),
      home: const RootGatekeeper(),
    );
  }
}

class RootGatekeeper extends StatelessWidget {
  const RootGatekeeper({super.key});

  @override
  Widget build(BuildContext context) {
    // 1. If Supabase is not configured, show Setup Guide Screen
    if (!SupabaseConfig.isConfigured) {
      return const SupabaseSetupGuideScreen();
    }

    // 2. Otherwise, check Auth state
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
            ),
          );
        }

        final session = Supabase.instance.client.auth.currentSession;

        if (session == null) {
          return const AuthScreen();
        }

        // 3. User is authenticated, check their household status using a Realtime Stream on their profile
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: Supabase.instance.client
              .from('profiles')
              .stream(primaryKey: ['id'])
              .eq('id', session.user.id),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'Error loading profile data: ${profileSnapshot.error}\n\nPlease verify you created the "profiles" table and the "on_auth_user_created" trigger in Supabase.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ),
              );
            }

            if (!profileSnapshot.hasData || profileSnapshot.data!.isEmpty) {
              // Show loading state while profile row triggers creation or fetches
              return const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Colors.deepPurpleAccent),
                      SizedBox(height: 16),
                      Text(
                        'Fetching profile...',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              );
            }

            final profile = profileSnapshot.data!.first;
            final householdId = profile['household_id'] as String?;

            if (householdId == null) {
              return const HouseholdScreen();
            }

            return GroceryListScreen(householdId: householdId);
          },
        );
      },
    );
  }
}

class SupabaseSetupGuideScreen extends StatelessWidget {
  const SupabaseSetupGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F0C20), Color(0xFF15102A), Color(0xFF1A1A2E)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.settings_suggest_outlined,
                    size: 80,
                    color: Colors.deepPurpleAccent,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Supabase Config Required',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'To get started with the "Live" Grocery List project, you must set up a Supabase project and add credentials.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.7),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Instructions:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurpleAccent,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildStepNum(1, 'Go to https://supabase.com and create a free project.'),
                        _buildStepNum(2, 'Open Project Settings -> API on your Supabase dashboard.'),
                        _buildStepNum(3, 'Copy the "Project URL" and the "anon public" API key.'),
                        _buildStepNum(4, 'Paste these values into:'),
                        const Padding(
                          padding: EdgeInsets.only(left: 28, top: 4, bottom: 8),
                          child: Text(
                            'lib/supabase_config.dart',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: Colors.purpleAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        _buildStepNum(5, 'Run the SQL script from our walkthrough in the SQL Editor on Supabase to initialize tables & RLS.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Update the configuration file, then restart the app to run.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: Colors.white.withOpacity(0.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepNum(int num, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Colors.deepPurpleAccent.withOpacity(0.2),
            child: Text(
              num.toString(),
              style: const TextStyle(fontSize: 11, color: Colors.deepPurpleAccent, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
