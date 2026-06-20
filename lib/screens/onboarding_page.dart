import 'package:flutter/material.dart';
import '../main.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  final List<_OnboardSlide> _slides = [
    _OnboardSlide(
      icon: Icons.school_rounded,
      iconBg: const Color(0xFF6C63FF),
      title: 'Welcome to StudyDeck!',
      subtitle:
      'Your AI-powered study companion. Learn smarter, not harder.',
      color: const Color(0xFF6C63FF),
      lightColor: const Color(0xFFEEEDFF),
    ),
    _OnboardSlide(
      icon: Icons.upload_file_rounded,
      iconBg: const Color(0xFFFF6584),
      title: 'Upload Your Notes',
      subtitle:
      'Drop in any TXT file and our AI instantly generates flashcards and a summary for you.',
      color: const Color(0xFFFF6584),
      lightColor: const Color(0xFFFFEEF2),
    ),
    _OnboardSlide(
      icon: Icons.style_rounded,
      iconBg: const Color(0xFF4ECDC4),
      title: 'Study with Flashcards',
      subtitle:
      'Flip through AI-generated cards, mark what you know, and track your mastery.',
      color: const Color(0xFF4ECDC4),
      lightColor: const Color(0xFFEEFAF9),
    ),
    _OnboardSlide(
      icon: Icons.auto_fix_high_rounded,
      iconBg: const Color(0xFFFFA726),
      title: 'AI Writing Humanizer',
      subtitle:
      'Paste any AI-written text and transform it into natural, human-sounding writing instantly.',
      color: const Color(0xFFFFA726),
      lightColor: const Color(0xFFFFF4E5),
    ),
    _OnboardSlide(
      icon: Icons.show_chart_rounded,
      iconBg: const Color(0xFF6C63FF),
      title: 'Track Your Progress',
      subtitle:
      'See your study streak, score trends, and mastered cards all in one place.',
      color: const Color(0xFF6C63FF),
      lightColor: const Color(0xFFEEEDFF),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(
        parent: _animController, curve: Curves.easeInOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  void _finish() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AuthGate()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];

    return Scaffold(
      backgroundColor: slide.lightColor,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Padding(
              padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Page indicator dots
                  Row(
                    children: List.generate(_slides.length, (i) {
                      final isActive = i == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 6),
                        width: isActive ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isActive
                              ? slide.color
                              : slide.color.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: slide.color,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Page content
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (i) async {
                  await _animController.reverse();
                  if (!mounted) return;
                  setState(() => _currentPage = i);
                  _animController.forward();
                },
                itemCount: _slides.length,
                itemBuilder: (context, index) {
                  final s = _slides[index];
                  return FadeTransition(
                    opacity: _fadeAnim,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Icon circle
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              color: s.iconBg,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: s.iconBg.withValues(alpha: 0.35),
                                  blurRadius: 40,
                                  offset: const Offset(0, 16),
                                ),
                              ],
                            ),
                            child: Icon(s.icon,
                                size: 80, color: Colors.white),
                          ),

                          const SizedBox(height: 48),

                          Text(
                            s.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF2D3142),
                              height: 1.2,
                            ),
                          ),

                          const SizedBox(height: 20),

                          Text(
                            s.subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Bottom button
            Padding(
              padding: const EdgeInsets.all(32),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: slide.color,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    _currentPage == _slides.length - 1
                        ? "Let's Go! 🚀"
                        : 'Next',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardSlide {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Color color;
  final Color lightColor;

  const _OnboardSlide({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.lightColor,
  });
}