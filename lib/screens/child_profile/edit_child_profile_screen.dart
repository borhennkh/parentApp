import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../services/child_service.dart';
import '../../models/child_profile.dart';
import '../../widgets/toast.dart';

// ──────────────────────────────────────────────────────────────────────────────
// Constants — mirror the Add Child screen so both feel like the same flow
// ──────────────────────────────────────────────────────────────────────────────
const _kPrimary      = Color(0xFF7A5AF8);
const _kPrimaryLight = Color(0xFFF0ECFF);
const _kInputFill    = Color(0xFFF5F4F9);
const _kBorder       = Color(0xFFECEAF5);
const _kTextDark     = Color(0xFF2D1B69);
const _kTextMid      = Color(0xFF5E5A7A);
const _kTextSoft     = Color(0xFF9893B4);
const _kBackground   = Color(0xFFF6F5FA);

const int _kAgeMin = 3;
const int _kAgeMax = 17;

class _AvatarOption {
  final String id;
  final String assetPath;
  final Color  bgColor;
  const _AvatarOption({
    required this.id,
    required this.assetPath,
    required this.bgColor,
  });
}

const double _kAvatarSize = 76.0;

const List<_AvatarOption> _kAvatars = [
  _AvatarOption(id: 'bear',    assetPath: 'assets/avatars/bear.png',    bgColor: Color(0xFFF7F1E6)),
  _AvatarOption(id: 'cat',     assetPath: 'assets/avatars/cat.png',     bgColor: Color(0xFFEAEDF5)),
  _AvatarOption(id: 'chicken', assetPath: 'assets/avatars/chicken.png', bgColor: Color(0xFFFFFAE8)),
  _AvatarOption(id: 'gorilla', assetPath: 'assets/avatars/gorilla.png', bgColor: Color(0xFFEBF0EE)),
  _AvatarOption(id: 'meerkat', assetPath: 'assets/avatars/meerkat.png', bgColor: Color(0xFFFFF0E6)),
  _AvatarOption(id: 'panda',   assetPath: 'assets/avatars/panda.png',   bgColor: Color(0xFFF2F2F2)),
  _AvatarOption(id: 'rabbit',  assetPath: 'assets/avatars/rabbit.png',  bgColor: Color(0xFFE8F8F3)),
];

// ──────────────────────────────────────────────────────────────────────────────
// Screen
// ──────────────────────────────────────────────────────────────────────────────
class EditChildProfileScreen extends StatefulWidget {
  final ChildProfile child;

  const EditChildProfileScreen({super.key, required this.child});

  @override
  State<EditChildProfileScreen> createState() => _EditChildProfileScreenState();
}

class _EditChildProfileScreenState extends State<EditChildProfileScreen>
    with TickerProviderStateMixin {

  // ── Form state ──
  final _formKey   = GlobalKey<FormState>();
  final _nameFocus = FocusNode();
  late final TextEditingController _nameCtrl;
  late int    _selectedAge;
  late String _selectedAvatarId;
  bool _autoValidate = false;
  bool _isSubmitting = false;

  // Originals so we can detect "no changes"
  late final String _originalName;
  late final int    _originalAge;
  late final String _originalAvatarId;

  bool get _isDirty {
    return _nameCtrl.text.trim() != _originalName
        || _selectedAge          != _originalAge
        || _selectedAvatarId     != _originalAvatarId;
  }

  bool get _isFormValid {
    final name = _nameCtrl.text.trim();
    return name.length >= 2;
  }

  // ── Animations ──
  late final AnimationController       _pageFadeCtrl;
  late final Animation<double>         _pageFade;
  late final Animation<Offset>         _pageSlide;
  late final List<AnimationController> _avatarCtrl;
  late final List<Animation<double>>   _avatarFade;

  @override
  void initState() {
    super.initState();

    // Pre-fill form with the current child
    _originalName     = widget.child.name;
    _originalAge      = widget.child.age;
    _originalAvatarId = widget.child.avatarId;

    _nameCtrl         = TextEditingController(text: _originalName);
    _selectedAge      = _originalAge.clamp(_kAgeMin, _kAgeMax);
    _selectedAvatarId = _originalAvatarId;

    _pageFadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _pageFade  = CurvedAnimation(parent: _pageFadeCtrl, curve: Curves.easeOut);
    _pageSlide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _pageFadeCtrl, curve: Curves.easeOut));
    _pageFadeCtrl.forward();

    _avatarCtrl = List.generate(
      _kAvatars.length,
      (_) => AnimationController(vsync: this, duration: const Duration(milliseconds: 240)),
    );
    _avatarFade = _avatarCtrl
        .map((c) => CurvedAnimation(parent: c, curve: Curves.easeOut))
        .toList();

    for (int i = 0; i < _kAvatars.length; i++) {
      Future.delayed(Duration(milliseconds: 260 + i * 65), () {
        if (mounted) _avatarCtrl[i].forward();
      });
    }

    _nameCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pageFadeCtrl.dispose();
    _nameFocus.dispose();
    _nameCtrl.dispose();
    for (final c in _avatarCtrl) c.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Age wheel picker
  // ──────────────────────────────────────────────────────────────────────────
  void _showAgePicker() {
    HapticFeedback.lightImpact();
    final initialIndex = (_selectedAge - _kAgeMin).clamp(0, _kAgeMax - _kAgeMin);
    final scrollCtrl   = FixedExtentScrollController(initialItem: initialIndex);
    int tempAge        = _kAgeMin + initialIndex;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40, height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDDAEC),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Select Age',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: _kTextDark,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 200,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              height: 52,
                              decoration: BoxDecoration(
                                color: _kPrimaryLight,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            ListWheelScrollView.useDelegate(
                              controller: scrollCtrl,
                              itemExtent: 52,
                              perspective: 0.003,
                              diameterRatio: 1.8,
                              physics: const FixedExtentScrollPhysics(),
                              onSelectedItemChanged: (index) {
                                HapticFeedback.selectionClick();
                                setSheetState(() => tempAge = _kAgeMin + index);
                              },
                              childDelegate: ListWheelChildBuilderDelegate(
                                childCount: _kAgeMax - _kAgeMin + 1,
                                builder: (context, index) {
                                  final age = _kAgeMin + index;
                                  final isSelected = age == tempAge;
                                  return Center(
                                    child: AnimatedDefaultTextStyle(
                                      duration: const Duration(milliseconds: 180),
                                      style: TextStyle(
                                        fontSize:   isSelected ? 28 : 20,
                                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                                        color:      isSelected ? _kPrimary : _kTextSoft,
                                      ),
                                      child: Text('$age'),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() => _selectedAge = tempAge);
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _kPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          child: const Text(
                            'Save',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Save ──
  Future<void> _onSave() async {
    setState(() => _autoValidate = true);
    if (!_formKey.currentState!.validate()) return;
    if (_isSubmitting) return;
    if (!_isDirty) {
      AppToast.error(context, 'No changes to save');
      return;
    }

    setState(() => _isSubmitting = true);
    FocusScope.of(context).unfocus();

    // Only send fields that actually changed
    final newName     = _nameCtrl.text.trim();
    final nameChanged   = newName          != _originalName;
    final ageChanged    = _selectedAge     != _originalAge;
    final avatarChanged = _selectedAvatarId != _originalAvatarId;

    try {
      final updated = await ChildService().updateChild(
        childId:  widget.child.id,
        name:     nameChanged   ? newName            : null,
        age:      ageChanged    ? _selectedAge       : null,
        avatarId: avatarChanged ? _selectedAvatarId  : null,
      );

      if (!mounted) return;
      AppToast.success(context, 'Profile updated');
      Navigator.pop(context, updated);
    } on UpdateChildException catch (e) {
      if (!mounted) return;
      AppToast.error(context, e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Build
  // ──────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _pageFade,
      child: SlideTransition(
        position: _pageSlide,
        child: Scaffold(
          backgroundColor: _kBackground,
          appBar: _buildAppBar(),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(child: _buildScrollBody()),
                _buildBottomButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kBackground,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 20,
          color: _kTextDark,
        ),
      ),
      title: const Text(
        'Edit Child Profile',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: _kTextDark,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  Widget _buildScrollBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const ClampingScrollPhysics(),
      child: Form(
        key: _formKey,
        autovalidateMode: _autoValidate
            ? AutovalidateMode.always
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),

            // ── Name ──
            _buildLabel("Child's Name"),
            const SizedBox(height: 10),
            _buildNameField(),
            const SizedBox(height: 24),

            // ── Age ──
            _buildLabel('Age'),
            const SizedBox(height: 10),
            _buildAgeTile(),
            const SizedBox(height: 32),

            // ── Avatar ──
            _buildLabel('Choose an Avatar'),
            const SizedBox(height: 16),
            _buildAvatarGrid(),
            const SizedBox(height: 32),

            _buildPrivacyNote(),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: _kTextMid,
        letterSpacing: 0.1,
      ),
    );
  }

  Widget _buildNameField() {
    return TextFormField(
      controller:         _nameCtrl,
      focusNode:          _nameFocus,
      keyboardType:       TextInputType.name,
      textCapitalization: TextCapitalization.words,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: _kTextDark,
      ),
      validator: (v) {
        final val = v?.trim() ?? '';
        if (val.isEmpty) return 'Name is required';
        if (val.length < 2) return 'Must be at least 2 characters';
        return null;
      },
      decoration: _inputDecoration(hint: 'Enter name'),
    );
  }

  Widget _buildAgeTile() {
    return GestureDetector(
      onTap: _showAgePicker,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color:        _kInputFill,
          borderRadius: BorderRadius.circular(14),
          border:       Border.all(color: _kBorder, width: 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$_selectedAge years old',
                style: const TextStyle(
                  fontSize:   15,
                  fontWeight: FontWeight.w500,
                  color:      _kTextDark,
                ),
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 20, color: _kTextSoft),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics:    const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:  3,
        crossAxisSpacing: 16,
        mainAxisSpacing:  12,
        mainAxisExtent:   _kAvatarSize + 4,
      ),
      itemCount: _kAvatars.length,
      itemBuilder: (context, index) {
        return FadeTransition(
          opacity: _avatarFade[index],
          child:   Center(
            child: SizedBox(
              width:  _kAvatarSize,
              height: _kAvatarSize,
              child:  _buildAvatarTile(_kAvatars[index]),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAvatarTile(_AvatarOption avatar) {
    final isSelected = _selectedAvatarId == avatar.id;
    const double innerPadding = _kAvatarSize * 0.16;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _selectedAvatarId = avatar.id);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve:    Curves.easeOut,
        transform: Matrix4.identity()
          ..scale(isSelected ? 1.05 : 1.0),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: avatar.bgColor,
          border: isSelected
              ? Border.all(color: _kPrimary, width: 2.0)
              : Border.all(color: Colors.transparent, width: 2.0),
        ),
        padding: const EdgeInsets.all(innerPadding),
        child: Image.asset(
          avatar.assetPath,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildPrivacyNote() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.shield_outlined, size: 15, color: _kTextSoft),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            "Your child's information is private and securely stored.",
            style: TextStyle(
              fontSize: 12.5,
              color:    _kTextSoft,
              height:   1.45,
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText:  hint,
      hintStyle: const TextStyle(fontSize: 15, color: _kTextSoft, fontWeight: FontWeight.w400),
      filled:         true,
      fillColor:      _kInputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:   const BorderSide(color: _kBorder, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:   const BorderSide(color: _kBorder, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:   const BorderSide(color: _kPrimary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:   BorderSide(color: AppColors.softRed.withOpacity(0.6), width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:   BorderSide(color: AppColors.softRed.withOpacity(0.8), width: 1.5),
      ),
      errorStyle: const TextStyle(fontSize: 12, height: 1.3),
    );
  }

  Widget _buildBottomButton() {
    final enabled = _isFormValid && _isDirty && !_isSubmitting;
    return Container(
      color: _kBackground,
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
      child: AnimatedOpacity(
        opacity:  enabled ? 1.0 : 0.38,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(
          width:  double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: enabled ? _onSave : null,
            style: ElevatedButton.styleFrom(
              backgroundColor:        _kPrimary,
              disabledBackgroundColor: _kPrimary,
              foregroundColor:        Colors.white,
              elevation:              0,
              shadowColor:            Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(27),
              ),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Save Changes',
                    style: TextStyle(
                      fontSize:      16,
                      fontWeight:    FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
