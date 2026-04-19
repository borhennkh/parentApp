import 'package:flutter/material.dart';
import '../services/story_ai_service.dart';

class DailyConfigScreen extends StatefulWidget {
  final String childId;
  final String parentId;

  const DailyConfigScreen({
    super.key,
    required this.childId,
    required this.parentId,
  });

  @override
  State<DailyConfigScreen> createState() => _DailyConfigScreenState();
}

class _DailyConfigScreenState extends State<DailyConfigScreen> {
  final StoryAiService _storyAiService = StoryAiService();
  bool _isLoading = false;

  String _activeTheme = "Facing Fear";
  int _characterCount = 3;
  String _valueFocus = "friendship";
  List<String> _selectedSpecies = ["Night Hag"]; // Example based on requirements

  final List<String> _themes = ["Mischief", "Discovery", "Courage", "Facing Fear"];
  final List<String> _speciesOptions = ["Demon", "Fairy", "Dragon", "Unicorn", "Night Hag"];

  Future<void> _submitConfig() async {
    setState(() => _isLoading = true);

    final success = await _storyAiService.createDailyConfig(
      parentId: widget.parentId,
      childId: widget.childId,
      activeTheme: _activeTheme,
      selectedSpecies: _selectedSpecies,
      characterCount: _characterCount,
      valueFocus: _valueFocus,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily configuration saved!')),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save configuration.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Storyteller Settings')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: ListView(
                children: [
                  const Text('Select Theme', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  DropdownButton<String>(
                    value: _activeTheme,
                    isExpanded: true,
                    items: _themes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _activeTheme = val);
                    },
                  ),
                  const SizedBox(height: 20),
                  
                  const Text('Value Focus', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  TextFormField(
                    initialValue: _valueFocus,
                    decoration: const InputDecoration(hintText: 'e.g., friendship, forgiveness'),
                    onChanged: (val) => _valueFocus = val,
                  ),
                  const SizedBox(height: 20),
                  
                  const Text('Character Count', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Slider(
                    value: _characterCount.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    label: _characterCount.toString(),
                    onChanged: (val) => setState(() => _characterCount = val.toInt()),
                  ),
                  const SizedBox(height: 20),

                  const Text('Selected Species', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Wrap(
                    spacing: 10,
                    children: _speciesOptions.map((species) {
                      final isSelected = _selectedSpecies.contains(species);
                      return FilterChip(
                        label: Text(species),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedSpecies.add(species);
                            } else {
                              _selectedSpecies.remove(species);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 40),

                  ElevatedButton(
                    onPressed: _selectedSpecies.isEmpty ? null : _submitConfig,
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: const Text('Save Configuration'),
                  ),
                ],
              ),
            ),
    );
  }
}
