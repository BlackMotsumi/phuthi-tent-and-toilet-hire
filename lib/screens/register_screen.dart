
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'customer_home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController =
      TextEditingController();

  final TextEditingController _phoneController =
      TextEditingController();

  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // =========================================================
  // TERMINAL LOGGER
  // =========================================================

  void _log(String message) {
    debugPrint('PHUTHI REGISTER: $message');
  }

  // =========================================================
  // MESSAGE DISPLAY
  // =========================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    debugPrint('');
    debugPrint('========================================');
    debugPrint(
      'PHUTHI REGISTRATION ${isError ? "ERROR" : "MESSAGE"}',
    );
    debugPrint(message);
    debugPrint('========================================');
    debugPrint('');

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  // =========================================================
  // REGISTER CUSTOMER
  // =========================================================

  Future<void> _register() async {
    _log('Registration button pressed.');

    if (!_formKey.currentState!.validate()) {
      _log('Validation failed. Registration stopped.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      _log('Starting customer registration.');
      _log('Customer name: $name');
      _log('Customer telephone: $phone');
      _log('Customer email: $email');

      final supabase = Supabase.instance.client;

      // CREATE CUSTOMER ACCOUNT
      final response = await supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': name,
          'phone_number': phone,
        },
      );

      _log('Supabase registration response received.');
      _log('User ID: ${response.user?.id}');
      _log('User email: ${response.user?.email}');
      _log('Session exists: ${response.session != null}');

      if (!mounted) return;

      // CHECK SESSION
      if (response.session == null || response.user == null) {
        _log('Registration returned no active session.');

        _showMessage(
          'Your account was created, but automatic login failed. '
          'Please check that email confirmation is disabled in Supabase.',
          isError: true,
        );

        return;
      }

      final userId = response.user!.id;

      _log('Customer authenticated successfully.');
      _log('Saving telephone number to customer profile.');

      // SAVE TELEPHONE NUMBER IN PROFILES TABLE
      await supabase
          .from('profiles')
          .update({
            'phone_number': phone,
          })
          .eq('id', userId);

      _log('Telephone number saved to customer profile.');

      // CHECK CUSTOMER PROFILE
      final profile = await supabase
          .from('profiles')
          .select('role, full_name, email, phone_number')
          .eq('id', userId)
          .maybeSingle();

      _log('Profile query completed.');
      _log('Profile result: $profile');

      if (!mounted) return;

      // VERIFY CUSTOMER PROFILE
      if (profile == null) {
        _log('ERROR: Customer profile was not found.');

        _showMessage(
          'Your account was created, but your customer profile '
          'could not be found. Please contact the administrator.',
          isError: true,
        );

        return;
      }

      // VERIFY TELEPHONE NUMBER
      final savedPhone = profile['phone_number'];

      if (savedPhone == null || savedPhone.toString().isEmpty) {
        _log('ERROR: Telephone number was not saved.');

        _showMessage(
          'Your account was created, but your telephone number '
          'could not be saved. Please contact the administrator.',
          isError: true,
        );

        return;
      }

      // VERIFY CUSTOMER ROLE
      final role = profile['role'];

      _log('Customer role returned: $role');

      if (role != 'customer') {
        _log('ERROR: Account does not have the customer role.');

        _showMessage(
          'Registration could not be completed because the '
          'customer role could not be verified.',
          isError: true,
        );

        return;
      }

      _log('Customer profile verified successfully.');
      _log('Telephone number verified successfully.');
      _log('Registration completed successfully.');

      _showMessage(
        'Your account was successfully created. Welcome to PHUTHI!',
      );

      _log('Opening customer dashboard...');

      // DIRECT NAVIGATION TO CUSTOMER DASHBOARD
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => const CustomerHomeScreen(),
        ),
        (route) => false,
      );

      _log('Customer dashboard navigation requested.');

    } on AuthException catch (error) {
      _log('SUPABASE AUTHENTICATION ERROR: ${error.message}');
      _log('STATUS CODE: ${error.statusCode}');

      _showMessage(
        'Registration authentication error: ${error.message}',
        isError: true,
      );

    } on PostgrestException catch (error) {
      _log('DATABASE ERROR: ${error.message}');
      _log('DATABASE CODE: ${error.code}');
      _log('DATABASE DETAILS: ${error.details}');
      _log('DATABASE HINT: ${error.hint}');

      _showMessage(
        'We could not save your customer details. '
        'Please contact the administrator.',
        isError: true,
      );

    } catch (error, stackTrace) {
      _log('UNEXPECTED REGISTRATION ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      _showMessage(
        'Something went wrong during registration. Please try again.',
        isError: true,
      );

    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }

      _log('Registration process finished.');
    }
  }

  // =========================================================
  // DISPOSE CONTROLLERS
  // =========================================================

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // =========================================================
  // USER INTERFACE
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    // LOGO / ICON
                    const Icon(
                      Icons.person_add_alt_1,
                      size: 65,
                      color: AppColors.primaryBlue,
                    ),

                    const SizedBox(height: 16),

                    // HEADING
                    const Text(
                      'JOIN PHUTHI',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.heading,
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Create your customer account and start '
                      'booking tents, toilets, chairs and other equipment.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body,
                    ),

                    const SizedBox(height: 30),

                    // FULL NAME
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.next,

                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        hintText: 'Enter your full name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your full name';
                        }

                        if (value.trim().length < 2) {
                          return 'Name must contain at least 2 characters';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // TELEPHONE NUMBER
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9+\s()-]'),
                        ),
                        LengthLimitingTextInputFormatter(20),
                      ],

                      decoration: const InputDecoration(
                        labelText: 'Telephone Number',
                        hintText: 'e.g. 078 123 4567',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your telephone number';
                        }

                        final digits = value.replaceAll(
                          RegExp(r'[^0-9]'),
                          '',
                        );

                        if (digits.length < 10 || digits.length > 15) {
                          return 'Enter a valid telephone number';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // EMAIL
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,

                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        hintText: 'example@email.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email address';
                        }

                        final emailPattern = RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        );

                        if (!emailPattern.hasMatch(value.trim())) {
                          return 'Please enter a valid email address';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // PASSWORD
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,

                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: 'Create a password',
                        prefixIcon: const Icon(Icons.lock_outline),

                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },

                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),

                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please create a password';
                        }

                        if (value.length < 6) {
                          return 'Password must contain at least 6 characters';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // CONFIRM PASSWORD
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,

                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        hintText: 'Enter your password again',
                        prefixIcon: const Icon(Icons.lock_reset),

                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },

                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),

                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please confirm your password';
                        }

                        if (value != _passwordController.text) {
                          return 'Passwords do not match';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 28),

                    // REGISTER BUTTON
                    ElevatedButton(
                      onPressed: _isLoading ? null : _register,

                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,

                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Text('CREATE ACCOUNT'),
                    ),

                    const SizedBox(height: 18),

                    // BACK TO LOGIN
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.pop(context),

                      child: const Text(
                        'Already have an account? Sign in',

                        style: TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // BUSINESS NAME
                    const Text(
                      'PHUTHI TENT AND TOILET HIRE',
                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),

                    const SizedBox(height: 6),

                    // SLOGAN
                    const Text(
                      'Those who trust in the lord like fowls',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
