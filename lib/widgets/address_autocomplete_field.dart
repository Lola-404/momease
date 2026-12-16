import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/address_suggestion.dart';
import '../services/places_service.dart';
import '../utils/app_styles.dart';

class AddressAutocompleteField extends StatefulWidget {
  const AddressAutocompleteField({
    super.key,
    required this.controller,
    required this.onSelected,
    this.label = 'Address',
    this.hintText = 'Search for centre address',
    this.validator,
    this.enabled = true,
  });

  final TextEditingController controller;

  final ValueChanged<AddressSuggestion> onSelected;

  final String label;

  final String hintText;

  final String? Function(String?)? validator;

  final bool enabled;

  @override
  State<AddressAutocompleteField> createState() =>
      _AddressAutocompleteFieldState();
}

class _AddressAutocompleteFieldState
    extends State<AddressAutocompleteField> {
  final PlacesService _placesService = PlacesService();

  final FocusNode _focusNode = FocusNode();

  Timer? _debounce;

  List<AddressSuggestion> _suggestions =
      <AddressSuggestion>[];

  bool _isLoading = false;

  bool _showSuggestions = false;

  /// Prevents programmatic controller changes from starting another search.
  bool _isSelectingSuggestion = false;

  /// True after the user selects one of the returned addresses.
  ///
  /// The selected address should remain in the field without reopening the
  /// suggestion panel until the user manually edits the address again.
  bool _hasSelectedSuggestion = false;

  String? _selectedAddressText;

  String? _errorMessage;

  int _searchRequestId = 0;

  static const Duration _debounceDuration =
      Duration(seconds: 1);

  static const int _minimumSearchLength = 3;

  @override
  void initState() {
    super.initState();

    widget.controller.addListener(
      _handleTextChanged,
    );

    _focusNode.addListener(
      _handleFocusChanged,
    );
  }

  @override
  void didUpdateWidget(
    covariant AddressAutocompleteField oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(
        _handleTextChanged,
      );

      widget.controller.addListener(
        _handleTextChanged,
      );

      _resetSelectionState();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();

    widget.controller.removeListener(
      _handleTextChanged,
    );

    _focusNode.removeListener(
      _handleFocusChanged,
    );

    _focusNode.dispose();

    _placesService.dispose();

    super.dispose();
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus) {
      return;
    }

    // If an address has already been selected and has not been edited,
    // simply focusing the field must not reopen the previous suggestions.
    if (_hasSelectedSuggestion &&
        widget.controller.text.trim() ==
            (_selectedAddressText ?? '').trim()) {
      return;
    }

    final String query =
        widget.controller.text.trim();

    if (query.length >= _minimumSearchLength &&
        (_suggestions.isNotEmpty ||
            _isLoading ||
            _errorMessage != null)) {
      setState(() {
        _showSuggestions = true;
      });
    }
  }

  void _handleTextChanged() {
    // The controller is being changed internally after selecting an address.
    // This is not user input and must not trigger another search.
    if (_isSelectingSuggestion) {
      return;
    }

    _debounce?.cancel();

    final String query =
        widget.controller.text.trim();

    // If the text is still exactly the selected address, keep the
    // suggestion panel closed.
    if (_hasSelectedSuggestion &&
        query == (_selectedAddressText ?? '').trim()) {
      if (mounted &&
          (_showSuggestions ||
              _suggestions.isNotEmpty ||
              _isLoading ||
              _errorMessage != null)) {
        setState(() {
          _isLoading = false;
          _suggestions = <AddressSuggestion>[];
          _errorMessage = null;
          _showSuggestions = false;
        });
      }

      return;
    }

    // The user has manually changed the selected address.
    // It is now treated as a new search query.
    if (_hasSelectedSuggestion) {
      _hasSelectedSuggestion = false;
      _selectedAddressText = null;
    }

    if (query.length < _minimumSearchLength) {
      _searchRequestId++;

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _suggestions = <AddressSuggestion>[];
        _errorMessage = null;
        _showSuggestions = false;
      });

      return;
    }

    if (!widget.enabled) {
      return;
    }

    if (mounted) {
      setState(() {
        _errorMessage = null;
        _showSuggestions = true;
      });
    }

    _debounce = Timer(
      _debounceDuration,
      () {
        _searchAddresses(query);
      },
    );
  }

  Future<void> _searchAddresses(
    String query,
  ) async {
    final String cleanedQuery = query.trim();

    if (cleanedQuery.length <
        _minimumSearchLength) {
      return;
    }

    // Never search the address that has just been selected.
    if (_hasSelectedSuggestion &&
        cleanedQuery ==
            (_selectedAddressText ?? '').trim()) {
      return;
    }

    final int requestId = ++_searchRequestId;

    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showSuggestions = true;
    });

    try {
      final List<AddressSuggestion> results =
          await _placesService.searchAddresses(
        cleanedQuery,
        limit: 5,
      );

      if (!mounted ||
          requestId != _searchRequestId) {
        return;
      }

      if (_hasSelectedSuggestion) {
        return;
      }

      if (widget.controller.text.trim() !=
          cleanedQuery) {
        return;
      }

      setState(() {
        _suggestions = results;
        _isLoading = false;
        _showSuggestions = true;
      });
    } on PlacesServiceException catch (error) {
      if (!mounted ||
          requestId != _searchRequestId) {
        return;
      }

      if (_hasSelectedSuggestion) {
        return;
      }

      setState(() {
        _suggestions = <AddressSuggestion>[];
        _isLoading = false;
        _errorMessage = error.message;
        _showSuggestions = true;
      });
    } catch (_) {
      if (!mounted ||
          requestId != _searchRequestId) {
        return;
      }

      if (_hasSelectedSuggestion) {
        return;
      }

      setState(() {
        _suggestions = <AddressSuggestion>[];
        _isLoading = false;
        _errorMessage =
            'Unable to search for addresses right now.';
        _showSuggestions = true;
      });
    }
  }

  void _selectSuggestion(
    AddressSuggestion suggestion,
  ) {
    _debounce?.cancel();

    // Invalidates any request that may still be running.
    _searchRequestId++;

    final String selectedText =
        suggestion.address.trim().isNotEmpty
            ? suggestion.address.trim()
            : suggestion.displayName.trim();

    _isSelectingSuggestion = true;
    _hasSelectedSuggestion = true;
    _selectedAddressText = selectedText;

    widget.controller.text = selectedText;

    widget.controller.selection =
        TextSelection.collapsed(
      offset: widget.controller.text.length,
    );

    if (mounted) {
      setState(() {
        _suggestions = <AddressSuggestion>[];
        _errorMessage = null;
        _isLoading = false;
        _showSuggestions = false;
      });
    }

    // Remove focus first so the address field cannot immediately reopen
    // the suggestion panel while the parent fills City/State/Postcode.
    _focusNode.unfocus();

    widget.onSelected(suggestion);

    _isSelectingSuggestion = false;
  }

  void _clearAddress() {
    _debounce?.cancel();

    _searchRequestId++;

    _isSelectingSuggestion = true;

    _hasSelectedSuggestion = false;
    _selectedAddressText = null;

    widget.controller.clear();

    _isSelectingSuggestion = false;

    if (mounted) {
      setState(() {
        _suggestions = <AddressSuggestion>[];
        _errorMessage = null;
        _isLoading = false;
        _showSuggestions = false;
      });
    }

    _focusNode.requestFocus();
  }

  void _retrySearch() {
    final String query =
        widget.controller.text.trim();

    if (query.length < _minimumSearchLength) {
      return;
    }

    if (_hasSelectedSuggestion &&
        query == (_selectedAddressText ?? '').trim()) {
      return;
    }

    _debounce?.cancel();

    _searchAddresses(query);
  }

  void _resetSelectionState() {
    _debounce?.cancel();

    _searchRequestId++;

    _isSelectingSuggestion = false;
    _hasSelectedSuggestion = false;
    _selectedAddressText = null;

    _suggestions = <AddressSuggestion>[];
    _errorMessage = null;
    _isLoading = false;
    _showSuggestions = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (
        BuildContext context,
        BoxConstraints constraints,
      ) {
        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              widget.label,
              style: AppStyles.inputLabel,
            ),
            const SizedBox(height: 7),

            TextFormField(
              controller: widget.controller,
              focusNode: _focusNode,
              enabled: widget.enabled,
              validator: widget.validator,
              keyboardType:
                  TextInputType.streetAddress,
              textInputAction:
                  TextInputAction.search,
              style: AppStyles.inputText,
              autovalidateMode:
                  AutovalidateMode
                      .onUserInteraction,
              decoration:
                  AppStyles.inputDecoration(
                hintText: widget.hintText,
                prefixIcon:
                    Icons.location_on_outlined,
                suffixIcon: _buildSuffixIcon(),
              ),
              onFieldSubmitted: (value) {
                final String query =
                    value.trim();

                if (_hasSelectedSuggestion &&
                    query ==
                        (_selectedAddressText ??
                                '')
                            .trim()) {
                  return;
                }

                if (query.length >=
                    _minimumSearchLength) {
                  _debounce?.cancel();

                  _searchAddresses(query);
                }
              },
              onTapOutside: (_) {
                FocusScope.of(context).unfocus();
              },
            ),

            if (_shouldShowPanel) ...[
              const SizedBox(height: 6),
              _buildSuggestionPanel(
                constraints,
              ),
            ],
          ],
        );
      },
    );
  }

  bool get _shouldShowPanel {
    if (!_showSuggestions) {
      return false;
    }

    if (_hasSelectedSuggestion) {
      return false;
    }

    final String query =
        widget.controller.text.trim();

    if (query.length < _minimumSearchLength) {
      return false;
    }

    return _isLoading ||
        _errorMessage != null ||
        _suggestions.isNotEmpty ||
        (!_isLoading &&
            _errorMessage == null &&
            _suggestions.isEmpty);
  }

  Widget? _buildSuffixIcon() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(15),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppStyles.purple,
          ),
        ),
      );
    }

    if (widget.controller.text
            .trim()
            .isNotEmpty &&
        widget.enabled) {
      return IconButton(
        onPressed: _clearAddress,
        tooltip: 'Clear address',
        icon: const Icon(
          Icons.close_rounded,
          size: 19,
          color: AppStyles.grey,
        ),
      );
    }

    return null;
  }

  Widget _buildSuggestionPanel(
    BoxConstraints constraints,
  ) {
    final double availableWidth =
        constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

    final double panelWidth =
        availableWidth.clamp(
      0.0,
      AppStyles.authMaxWidth,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: panelWidth,
      ),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(
          maxHeight: 270,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(14),
          border: Border.all(
            color: AppStyles.purple.withValues(
              alpha: 0.16,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: 0.07,
              ),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius:
              BorderRadius.circular(14),
          child: _buildPanelContent(),
        ),
      ),
    );
  }

  Widget _buildPanelContent() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppStyles.purple,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Searching Malaysian addresses...',
                style: AppStyles.helperText,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 19,
              color: AppStyles.grey,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _errorMessage!,
                style: AppStyles.helperText,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _retrySearch,
              style:
                  AppStyles.textButtonStyle(),
              child: const Text(
                'Retry',
                style: AppStyles.textButton,
              ),
            ),
          ],
        ),
      );
    }

    if (_suggestions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.location_searching_rounded,
              size: 19,
              color: AppStyles.grey,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'No matching Malaysian address found. '
                'Try adding the street, area, or city.',
                style: AppStyles.helperText,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const ClampingScrollPhysics(),
      itemCount: _suggestions.length,
      separatorBuilder: (
        BuildContext context,
        int index,
      ) {
        return Divider(
          height: 1,
          thickness: 1,
          indent: 46,
          color: AppStyles.grey.withValues(
            alpha: 0.14,
          ),
        );
      },
      itemBuilder: (
        BuildContext context,
        int index,
      ) {
        return _buildSuggestionItem(
          _suggestions[index],
        );
      },
    );
  }

  Widget _buildSuggestionItem(
    AddressSuggestion suggestion,
  ) {
    final String primaryText =
        suggestion.primaryText.trim().isNotEmpty
            ? suggestion.primaryText.trim()
            : suggestion.displayName.trim();

    final String secondaryText =
        suggestion.secondaryText.trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _selectSuggestion(suggestion);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          child: Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      AppStyles.purple.withValues(
                    alpha: 0.08,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: AppStyles.purple,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryText,
                      maxLines: 2,
                      overflow:
                          TextOverflow.ellipsis,
                      style: AppStyles.inputText,
                    ),
                    if (secondaryText
                        .isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        secondaryText,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style:
                            AppStyles.helperText,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}