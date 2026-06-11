class SupabaseConfig {
  // Replace these with your own Supabase project credentials from the Supabase Dashboard
  static const String url = 'https://eqbtggexnbmzgvnkgoiv.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVxYnRnZ2V4bmJtemd2bmtnb2l2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODExNTcxOTgsImV4cCI6MjA5NjczMzE5OH0.tF8DK_PyL2tZKq9Ls260t67G7WZbhrdnCjwlWAtcWJs';

  static bool get isConfigured {
    return url != 'YOUR_SUPABASE_URL' && anonKey != 'YOUR_SUPABASE_ANON_KEY';
  }
}
