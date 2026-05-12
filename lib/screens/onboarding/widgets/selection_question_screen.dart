import 'package:flutter/material.dart';
import '../models/onboarding_data.dart';

/// Reusable template for selection/question screens (pages 3, 5, 7, 9)
class SelectionQuestionScreen extends StatefulWidget {
  final OnboardingScreenData data;
  final VoidCallback onNext;
  final Function(String key, dynamic value) onUpdateResponse;
  final Map<String, dynamic> currentResponses;

  const SelectionQuestionScreen({
    super.key,
    required this.data,
    required this.onNext,
    required this.onUpdateResponse,
    required this.currentResponses,
  });

  @override
  State<SelectionQuestionScreen> createState() =>
      _SelectionQuestionScreenState();
}

class _SelectionQuestionScreenState extends State<SelectionQuestionScreen> {
  dynamic _selectedValue;

  @override
  void initState() {
    super.initState();
    // Restore previous selection if exists
    if (widget.data.responseKey != null) {
      _selectedValue = widget.currentResponses[widget.data.responseKey];
    }
  }

  void _selectOption(dynamic value) {
    setState(() {
      _selectedValue = value;
    });
    if (widget.data.responseKey != null) {
      widget.onUpdateResponse(widget.data.responseKey!, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 16),
          // Question Title
          Text(
            widget.data.question ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Color(0xFF3F3D56),
              height: 1.4,
            ),
          ),
          
          // Subtitle (if exists)
          if (widget.data.questionSubtitle != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                widget.data.questionSubtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF6E6E8D),
                  height: 1.5,
                ),
              ),
            ),
          ],
          
          const SizedBox(height: 32),
          
          // Selection Cards
          Expanded(
            child: ListView.builder(
              itemCount: widget.data.options?.length ?? 0,
              itemBuilder: (context, index) {
                final option = widget.data.options![index];
                final isSelected = _selectedValue == option.value;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildExpandableCard(
                    title: option.title,
                    description: option.description,
                    value: option.value,
                    isSelected: isSelected,
                  ),
                );
              },
            ),
          ),
          
          // Continue Button
          Padding(
            padding: const EdgeInsets.only(bottom: 40, top: 8),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _selectedValue != null ? widget.onNext : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7A5AF8),
                  disabledBackgroundColor:
                      const Color(0xFF7A5AF8).withOpacity(0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: _selectedValue != null ? 2 : 0,
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableCard({
    required String title,
    required String description,
    required dynamic value,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => _selectOption(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF7A5AF8) : const Color(0xFFF1F1F4),
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF7A5AF8).withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main title text
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF3F3D56),
              ),
            ),
            // Expanded description
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        description,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withOpacity(0.95),
                          height: 1.5,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
