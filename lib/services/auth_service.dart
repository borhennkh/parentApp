import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

class AuthService {
  final _storage = const FlutterSecureStorage();

  // Keycloak configuration
  final String realm = "kids-app";
  final String clientId = "mobile-app";
  
  // Unique prefix for easy log filtering
  void _log(String message) {
    debugPrint("🔐🔐🔐 AUTH >>> $message");
  }

  // Decode the JWT locally and extract the 'sub' claim (Keycloak user ID).
  // The backend no longer includes keycloakId in the response DTO.
  String? _extractSubFromToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      return map['sub'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<bool> login(String email, String password) async {
    final url = Uri.parse(
      "${AppConfig.keycloakBaseUrl}/realms/$realm/protocol/openid-connect/token",
    );

    _log("═══════════════════════════════════════════");
    _log("KEYCLOAK LOGIN ATTEMPT");
    _log("═══════════════════════════════════════════");
    _log("URL: $url");
    _log("Realm: $realm");
    _log("Client ID: $clientId");
    _log("Username: $email");
    _log("───────────────────────────────────────────");

    try {
      _log("📡 Sending HTTP POST request...");
      
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: {
          "grant_type": "password",
          "client_id": clientId,
          "username": email,
          "password": password,
        },
      ).timeout(const Duration(seconds: 10));

      _log("📥 Response received:");
      _log("Status Code: ${response.statusCode}");
      _log("Response Body: ${response.body}");
      _log("───────────────────────────────────────────");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final accessToken = data["access_token"];
        final refreshToken = data["refresh_token"];

        if (accessToken == null || refreshToken == null) {
          _log("❌ ERROR: Tokens are null in response");
          return false;
        }

        // Store securely
        await _storage.write(key: "access_token", value: accessToken);
        await _storage.write(key: "refresh_token", value: refreshToken);

        _log("✅ LOGIN SUCCESS");
        _log("✅ ACCESS TOKEN STORED");
        _log("═══════════════════════════════════════════");

        return true;
      } else {
        _log("❌ LOGIN FAILED");
        _log("Status: ${response.statusCode}");
        _log("Error body: ${response.body}");
        _log("═══════════════════════════════════════════");
        return false;
      }
    } catch (e) {
      _log("❌ ERROR DURING LOGIN:");
      _log("Error type: ${e.runtimeType}");
      _log("Error message: $e");
      _log("═══════════════════════════════════════════");
      return false;
    }
  }

  // Register new user directly in Keycloak
  Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    _log("═══════════════════════════════════════════");
    _log("📝 KEYCLOAK REGISTRATION ATTEMPT");
    _log("═══════════════════════════════════════════");
    _log("First Name: $firstName");
    _log("Last Name: $lastName");
    _log("Email: $email");
    _log("───────────────────────────────────────────");

    try {
      // Step 1: Get admin access token
      _log("Step 1: Getting admin token...");
      final adminTokenUrl = Uri.parse(
        "${AppConfig.keycloakBaseUrl}/realms/master/protocol/openid-connect/token",
      );

      final adminTokenResponse = await http.post(
        adminTokenUrl,
        headers: {"Content-Type": "application/x-www-form-urlencoded"},
        body: {
          "grant_type": "password",
          "client_id": "admin-cli",
          "username": "admin",
          "password": "admin",
        },
      ).timeout(const Duration(seconds: 10));

      if (adminTokenResponse.statusCode != 200) {
        _log("❌ Failed to get admin token");
        _log("Status: ${adminTokenResponse.statusCode}");
        _log("Response: ${adminTokenResponse.body}");
        _log("═══════════════════════════════════════════");
        return {
          'success': false,
          'message': 'Registration service unavailable. Please contact support.',
        };
      }

      final adminTokenData = jsonDecode(adminTokenResponse.body);
      final adminToken = adminTokenData['access_token'];
      _log("✅ Admin token obtained");

      // Step 2: Create user in Keycloak
      _log("Step 2: Creating user in Keycloak...");
      final username = email.split('@')[0];
      
      final createUserUrl = Uri.parse(
        "${AppConfig.keycloakBaseUrl}/admin/realms/$realm/users",
      );

      final createUserResponse = await http.post(
        createUserUrl,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $adminToken",
        },
        body: jsonEncode({
          "username": username,
          "email": email,
          "firstName": firstName,
          "lastName": lastName,
          "enabled": true,
          "emailVerified": true,
          "credentials": [
            {
              "type": "password",
              "value": password,
              "temporary": false,
            }
          ],
        }),
      ).timeout(const Duration(seconds: 10));

      _log("Create user response: ${createUserResponse.statusCode}");

      if (createUserResponse.statusCode == 201) {
        _log("✅ User created successfully");
        
        // Extract user ID from Location header
        final location = createUserResponse.headers['location'];
        String? userId;
        if (location != null) {
          userId = location.split('/').last;
          _log("User ID: $userId");

          // Step 3: Assign PARENT role
          _log("Step 3: Assigning PARENT role...");
          
          // Get PARENT role ID
          final getRoleUrl = Uri.parse(
            "${AppConfig.keycloakBaseUrl}/admin/realms/$realm/roles/PARENT",
          );
          
          final getRoleResponse = await http.get(
            getRoleUrl,
            headers: {
              "Authorization": "Bearer $adminToken",
            },
          ).timeout(const Duration(seconds: 10));

          if (getRoleResponse.statusCode == 200) {
            final roleData = jsonDecode(getRoleResponse.body);
            final roleId = roleData['id'];
            final roleName = roleData['name'];
            
            // Assign role to user
            final assignRoleUrl = Uri.parse(
              "${AppConfig.keycloakBaseUrl}/admin/realms/$realm/users/$userId/role-mappings/realm",
            );
            
            final assignRoleResponse = await http.post(
              assignRoleUrl,
              headers: {
                "Content-Type": "application/json",
                "Authorization": "Bearer $adminToken",
              },
              body: jsonEncode([
                {
                  "id": roleId,
                  "name": roleName,
                }
              ]),
            ).timeout(const Duration(seconds: 10));

            if (assignRoleResponse.statusCode == 204) {
              _log("✅ PARENT role assigned");
            } else {
              _log("⚠️  Role assignment failed but user created");
            }
          }
        }

        _log("✅ REGISTRATION SUCCESS");
        _log("═══════════════════════════════════════════");
        
        return {
          'success': true,
          'message': 'Registration successful! You can now login.',
          'userId': userId,
        };
      } else if (createUserResponse.statusCode == 409) {
        _log("❌ CONFLICT - Email or username already exists");
        _log("═══════════════════════════════════════════");
        
        return {
          'success': false,
          'message': 'Email already registered. Please use a different email.',
        };
      } else {
        _log("❌ REGISTRATION FAILED");
        _log("Status: ${createUserResponse.statusCode}");
        _log("Response: ${createUserResponse.body}");
        _log("═══════════════════════════════════════════");
        
        return {
          'success': false,
          'message': 'Registration failed. Please try again.',
        };
      }
    } catch (e) {
      _log("❌ ERROR DURING REGISTRATION:");
      _log("Error type: ${e.runtimeType}");
      _log("Error message: $e");
      _log("═══════════════════════════════════════════");
      _log("⚠️  TROUBLESHOOTING:");
      _log("1. Make sure Keycloak is running on ${AppConfig.keycloakBaseUrl}");
      _log("2. Verify admin credentials (admin/admin)");
      _log("3. Check network connectivity");
      _log("4. Ensure PARENT role exists in Keycloak realm");
      _log("═══════════════════════════════════════════");
      
      return {
        'success': false,
        'message': 'Network error. Please check your connection and try again.',
      };
    }
  }

  Future<String?> getAccessToken() async {
    return await _storage.read(key: "access_token");
  }

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: "refresh_token");
  }

  Future<bool> isLoggedIn() async {
    final accessToken = await getAccessToken();
    return accessToken != null && accessToken.isNotEmpty;
  }

  Future<void> logout() async {
    _log("═══════════════════════════════════════════");
    _log("🚪 LOGGING OUT");
    _log("═══════════════════════════════════════════");
    await _storage.deleteAll();
    _log("✅ All tokens cleared from storage");
    _log("═══════════════════════════════════════════");
  }

  // Refresh access token using refresh token
  Future<bool> refreshAccessToken() async {
    _log("═══════════════════════════════════════════");
    _log("🔄 REFRESHING ACCESS TOKEN");
    _log("═══════════════════════════════════════════");
    
    try {
      final refreshToken = await getRefreshToken();
      
      if (refreshToken == null) {
        _log("❌ No refresh token found");
        _log("═══════════════════════════════════════════");
        return false;
      }
      
      _log("✅ Refresh token found");
      
      final url = Uri.parse(
        "${AppConfig.keycloakBaseUrl}/realms/$realm/protocol/openid-connect/token",
      );
      
      _log("Calling: $url");
      _log("───────────────────────────────────────────");
      
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: {
          "grant_type": "refresh_token",
          "client_id": clientId,
          "refresh_token": refreshToken,
        },
      ).timeout(const Duration(seconds: 10));
      
      _log("📥 Response: ${response.statusCode}");
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newAccessToken = data["access_token"];
        final newRefreshToken = data["refresh_token"];
        
        if (newAccessToken != null) {
          await _storage.write(key: "access_token", value: newAccessToken);
          if (newRefreshToken != null) {
            await _storage.write(key: "refresh_token", value: newRefreshToken);
          }
          
          _log("✅ TOKEN REFRESH SUCCESS");
          _log("✅ New tokens stored");
          _log("═══════════════════════════════════════════");
          return true;
        }
      } else {
        _log("❌ Refresh failed: ${response.statusCode}");
        _log("Response: ${response.body}");
        _log("═══════════════════════════════════════════");
      }
    } catch (e) {
      _log("❌ ERROR DURING TOKEN REFRESH:");
      _log("Error: $e");
      _log("═══════════════════════════════════════════");
    }
    
    return false;
  }

  // Test connectivity to Keycloak server
  Future<bool> testConnection() async {
    final url = Uri.parse("${AppConfig.keycloakBaseUrl}/realms/$realm");
    
    _log("═══════════════════════════════════════════");
    _log("🔧 TESTING KEYCLOAK CONNECTION");
    _log("═══════════════════════════════════════════");
    _log("Testing URL: $url");
    
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      _log("✅ Connection successful!");
      _log("Status: ${response.statusCode}");
      _log("═══════════════════════════════════════════");
      return response.statusCode == 200;
    } catch (e) {
      _log("❌ Connection failed!");
      _log("Error: $e");
      _log("═══════════════════════════════════════════");
      _log("⚠️  TROUBLESHOOTING TIPS:");
      _log("1. Make sure Keycloak is running on 192.168.1.18:8080");
      _log("2. Check if device is on same network");
      _log("3. Try ping 192.168.1.18 from device");
      _log("4. Verify firewall allows port 8080");
      _log("═══════════════════════════════════════════");
      return false;
    }
  }

  // Fetch parent profile from backend API
  Future<Map<String, dynamic>?> fetchParentProfile({bool isRetry = false}) async {
    _log("═══════════════════════════════════════════");
    _log("📡 FETCHING PARENT PROFILE FROM BACKEND");
    _log("═══════════════════════════════════════════");
    
    try {
      // Get access token from secure storage
      final accessToken = await getAccessToken();
      
      if (accessToken == null) {
        _log("❌ No access token found in storage");
        _log("═══════════════════════════════════════════");
        return null;
      }
      
      _log("✅ Access token retrieved from storage");
      _log("Token length: ${accessToken.length} characters");
      
      final url = Uri.parse("${AppConfig.backendBaseUrl}/parent/me");
      _log("Backend URL: $url");
      _log("───────────────────────────────────────────");
      _log("📤 Sending GET request with Bearer token...");
      
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $accessToken",
        },
      ).timeout(const Duration(seconds: 10));
      
      _log("📥 Response received:");
      _log("Status Code: ${response.statusCode}");
      _log("Response Body: ${response.body}");
      _log("───────────────────────────────────────────");
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;

        // Backend no longer returns keycloakId in the response DTO (security).
        // Decode it locally from the stored JWT and inject it into the map so
        // the rest of the app (onboarding routing, SharedPreferences keys) keeps working.
        data['keycloakId'] = _extractSubFromToken(accessToken ?? '') ?? '';

        _log("✅ PARENT PROFILE FETCHED SUCCESSFULLY");
        _log("Parent ID: ${data['id']}");
        _log("Keycloak ID (from JWT): ${data['keycloakId']}");
        _log("Username: ${data['username']}");
        _log("═══════════════════════════════════════════");
        return data;
      } else if (response.statusCode == 401) {
        _log("❌ UNAUTHORIZED - Token is invalid or expired");
        _log("Response: ${response.body}");
        
        // Try to refresh token and retry once
        if (!isRetry) {
          _log("🔄 Attempting to refresh token...");
          final refreshed = await refreshAccessToken();
          
          if (refreshed) {
            _log("✅ Token refreshed! Retrying request...");
            _log("═══════════════════════════════════════════");
            return await fetchParentProfile(isRetry: true);
          } else {
            _log("❌ Token refresh failed");
            _log("═══════════════════════════════════════════");
          }
        } else {
          _log("❌ Already retried with refreshed token");
          _log("═══════════════════════════════════════════");
        }
        return null;
      } else {
        _log("❌ FAILED TO FETCH PROFILE");
        _log("Status: ${response.statusCode}");
        _log("Response: ${response.body}");
        _log("═══════════════════════════════════════════");
        return null;
      }
    } catch (e) {
      _log("❌ ERROR DURING PROFILE FETCH:");
      _log("Error type: ${e.runtimeType}");
      _log("Error message: $e");
      _log("═══════════════════════════════════════════");
      _log("⚠️  TROUBLESHOOTING:");
      _log("1. Check backend is running on 192.168.1.18:3000");
      _log("2. Verify CORS is enabled in backend");
      _log("3. Check JWT validation matches Keycloak config");
      _log("4. Verify network connectivity");
      _log("═══════════════════════════════════════════");
      return null;
    }
  }

  // Mark onboarding as completed for the current user
  Future<bool> completeOnboarding() async {
    _log("═══════════════════════════════════════════");
    _log("✅ MARKING ONBOARDING AS COMPLETED");
    _log("═══════════════════════════════════════════");
    
    try {
      final accessToken = await getAccessToken();
      
      if (accessToken == null) {
        _log("❌ No access token found");
        _log("═══════════════════════════════════════════");
        return false;
      }
      
      final url = Uri.parse("${AppConfig.backendBaseUrl}/parent/me/onboarding");
      _log("Backend URL: $url");
      
      final response = await http.patch(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $accessToken",
        },
      ).timeout(const Duration(seconds: 10));
      
      _log("📥 Response: ${response.statusCode}");
      
      if (response.statusCode == 200) {
        _log("✅ ONBOARDING COMPLETED SUCCESSFULLY");
        _log("═══════════════════════════════════════════");
        return true;
      } else {
        _log("❌ Failed to complete onboarding");
        _log("Response: ${response.body}");
        _log("═══════════════════════════════════════════");
        return false;
      }
    } catch (e) {
      _log("❌ ERROR DURING ONBOARDING COMPLETION:");
      _log("Error: $e");
      _log("═══════════════════════════════════════════");
      return false;
    }
  }
}
