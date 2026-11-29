import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Application.Storage;

class TibberWidgetSettingsView extends WatchUi.View {
    private const HEADER_TOP_INSET = 20;
    private const VERTICAL_INSET = 26;
    private const SECTION_GAP = 14;
    private const TITLE_DIVIDER_OFFSET = 30;
    private const OPTION_ROW_HEIGHT = Theme.ROW_HEIGHT;
    private const FEE_ROW_HEIGHT = Theme.ROW_HEIGHT;
    private const RESOLUTION_ROW_HEIGHT = 44;
    private const SELECTION_SIDE_INSET = Theme.SPACE_SIDE_INSET;
    private const FEE_LABEL_X = Theme.SPACE_LABEL_X;
    private const FEE_VALUE_RIGHT_INSET = Theme.SPACE_LABEL_X;
    private const FOCUS_LINE_X = Theme.FOCUS_BAR_X;
    private const OPTION_COUNT = 6;

    private var _widgetView;
    private var _priceCache;
    private var _priceToggle;
    private var _resolutionControl;
    private var _fontCaption;
    private var _fontOption;
    private var _fontDisplay;
    private var _selectedOption;
    private var _optionOrder as Array<Number>;
    private var _screenHeight;
    private var _screenWidth;
    private var _scrollOffset;
    private var _buildTime;
    private var _captionHeight;

    function initialize(widgetView, tinyFont, smallFont, displayFont) {
        View.initialize();
        _widgetView = widgetView;
        _priceCache = new TibberPriceCache();
        _priceToggle = new TibberToggle();
        _resolutionControl = new TibberSegmentedControl();
        _fontCaption = tinyFont;
        _fontOption = smallFont;
        _fontDisplay = displayFont;
        _optionOrder = getOptionOrder();
        _selectedOption = _optionOrder[0];
        _screenHeight = 0;
        _screenWidth = 0;
        _scrollOffset = 0;
        _buildTime = loadBuildTime();
        _captionHeight = 0;
    }

    function onUpdate(dc) {
        var width = dc.getWidth();
        var height = dc.getHeight();
        _screenHeight = height;
        _screenWidth = width;
        _captionHeight = dc.getFontHeight(_fontCaption);
        _optionOrder = getOptionOrder();
        if (_optionOrder.indexOf(_selectedOption) < 0) {
            _selectedOption = _optionOrder[0];
        }
        scrollSelectionIntoView();
        dc.setColor(Theme.TEXT_PRIMARY, Theme.BACKGROUND);
        dc.clear();

        var titleY = VERTICAL_INSET + HEADER_TOP_INSET - _scrollOffset;
        drawCenteredRow(dc, width, titleY, str(Rez.Strings.SettingsTitle), _fontOption);
        var dividerY = titleY + TITLE_DIVIDER_OFFSET;
        dc.setColor(Theme.TEXT_SECONDARY, Theme.BACKGROUND);
        dc.drawLine(SELECTION_SIDE_INSET, dividerY, width - SELECTION_SIDE_INSET, dividerY);
        var rowsTop = getListTop() - _scrollOffset;
        var taxesIncluded = _widgetView.getCurrentPriceType().equals("TOTAL");
        _priceToggle.setEnabled(true);
        _priceToggle.draw(dc, width, rowsTop + getOptionTop(0), OPTION_ROW_HEIGHT,
            str(Rez.Strings.TaxesAndFees), taxesIncluded, _selectedOption == 0,
            _fontOption, _fontCaption);

        if (!feesSupported()) {
            // Grid fees and energy tax are Swedish tariffs; elsewhere the price is Tibber's own figure.
            dc.setColor(Theme.TEXT_SECONDARY, Theme.BACKGROUND);
            dc.drawText(width / 2, rowsTop + getOptionTop(1) + OPTION_ROW_HEIGHT / 2, _fontCaption,
                str(taxesIncluded ? Rez.Strings.TotalPerTibber : Rez.Strings.TaxesExcluded),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            drawResolutionControl(dc, width, rowsTop + getOptionTop(4));
            drawVersionLabel(dc, width, rowsTop);
            return;
        }

        var networkFeesIncluded = getNetworkFeesIncluded();
        _priceToggle.setEnabled(taxesIncluded);
        _priceToggle.draw(dc, width, rowsTop + getOptionTop(1), OPTION_ROW_HEIGHT,
            str(Rez.Strings.NetworkFees), networkFeesIncluded, _selectedOption == 1, _fontOption, _fontCaption);

        drawFeeOption(dc, width, rowsTop + getOptionTop(2), 2, str(Rez.Strings.FixedNetworkFee),
            _priceCache.getFixedNetworkFee().format("%.0f") + " " + TibberCurrency.unitLabel("SEK"), networkFeesIncluded);
        drawFeeOption(dc, width, rowsTop + getOptionTop(3), 3, str(Rez.Strings.VariableNetworkFee),
            _priceCache.getVariableNetworkFee().format("%.0f") + str(Rez.Strings.PercentUnit), networkFeesIncluded);
        drawResolutionControl(dc, width, rowsTop + getOptionTop(4));
        drawFeeOption(dc, width, rowsTop + getOptionTop(5), 5, str(Rez.Strings.EnergyTax),
            _priceCache.getEnergyTax().format("%.0f") + " " + TibberCurrency.unitLabel("SEK"), networkFeesIncluded);
        drawVersionLabel(dc, width, rowsTop);
    }

    private function drawVersionLabel(dc, width, rowsTop) {
        dc.setColor(Theme.TEXT_DISABLED, Theme.BACKGROUND);
        dc.drawText(width / 2, rowsTop + getVersionCenter(), _fontCaption, "v" + str(Rez.JsonData.AppVersion),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (_buildTime != null) {
            dc.drawText(width / 2, rowsTop + getVersionCenter() + _captionHeight, _fontCaption, _buildTime,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Build timestamp, generated by the dev build scripts into a resource that store builds
    // (monkey-release.jungle) do not include, so production versions show only the version.
    private function loadBuildTime() {
        if (Rez.JsonData has :BuildTime) {
            return WatchUi.loadResource(Rez.JsonData.BuildTime) as String;
        }
        return null;
    }

    // Center of the non-selectable version label, below the last visible row (option 5, or the
    // tax caption drawn in option 1's slot when fees are unsupported).
    private function getVersionCenter() {
        return getOptionTop(feesSupported() ? 5 : 1) + OPTION_ROW_HEIGHT + SECTION_GAP;
    }

    function moveSelection(direction) {
        var optionCount = _optionOrder.size();
        for (var index = 0; index < optionCount; index += 1) {
            if (_optionOrder[index] == _selectedOption) {
                _selectedOption = _optionOrder[(index + direction + optionCount) % optionCount];
                break;
            }
        }
        scrollSelectionIntoView();
        WatchUi.requestUpdate();
        return true;
    }

    function selectCurrentOption() {
        applyOption(_selectedOption);
        return true;
    }

    function selectOptionAt(x, y) {
        var bodyTop = VERTICAL_INSET + HEADER_TOP_INSET + TITLE_DIVIDER_OFFSET - _scrollOffset;
        if (x < 0 || x >= _screenWidth || y < bodyTop || y >= _screenHeight) {
            return true;
        }
        var bodyY = y - getListTop() + _scrollOffset;
        for (var option = 0; option < OPTION_COUNT; option++) {
            if (_optionOrder.indexOf(option) < 0) {
                continue;
            }
            var optionTop = getOptionTop(option);
            if (bodyY >= optionTop && bodyY < optionTop + getOptionHeight(option)) {
                _selectedOption = option;
                if (option == 4) {
                    var selectedIndex = _resolutionControl.getIndexAt(x, SELECTION_SIDE_INSET, _screenWidth - SELECTION_SIDE_INSET * 2);
                    setResolutionForIndex(selectedIndex);
                } else {
                    applyOption(option);
                }
                return true;
            }
        }
        return true;
    }

    private function applyOption(option) {
        _selectedOption = option;
        if (option == 0) {
            var nextPriceType = _widgetView.getCurrentPriceType().equals("SPOT") ? "TOTAL" : "SPOT";
            if (nextPriceType.equals("SPOT")) {
                Storage.setValue("tibber_network_fees_enabled", false);
            }
            _widgetView.setCurrentPriceType(nextPriceType);
        } else if (option == 1) {
            if (_widgetView.getCurrentPriceType().equals("TOTAL")) {
                Storage.setValue("tibber_network_fees_enabled", !getNetworkFeesIncluded());
            }
        } else if (option == 2 || option == 3) {
            if (getNetworkFeesIncluded()) {
                openNetworkFeeDetails(option);
            }
        } else if (option == 5) {
            if (getNetworkFeesIncluded()) {
                openNetworkFeeDetails(option);
            }
        } else {
            var nextResolution = _widgetView.getCurrentPriceResolution().equals("HOURLY") ? "QUARTER_HOURLY" : "HOURLY";
            _widgetView.setCurrentPriceResolution(nextResolution);
        }
        WatchUi.requestUpdate();
    }

    function openSelectedNetworkFeeDetails() {
        if (getNetworkFeesIncluded() && (_selectedOption == 2 || _selectedOption == 3)) {
            openNetworkFeeDetails(_selectedOption);
        } else if (_selectedOption == 5 && getNetworkFeesIncluded()) {
            openNetworkFeeDetails(_selectedOption);
        }
        return true;
    }

    private function openNetworkFeeDetails(feeOption) {
        var detailView = new TibberNetworkFeeDetailView(feeOption, _fontCaption, _fontOption, _fontDisplay);
        var detailDelegate = new TibberNetworkFeeDetailDelegate(detailView);
        WatchUi.pushView(detailView, detailDelegate, WatchUi.SLIDE_UP);
    }

    function adjustNetworkFee(feeOption, direction) {
        if (!getNetworkFeesIncluded()) {
            return true;
        }
        if (feeOption == 2) {
            var fixedFee = _priceCache.getFixedNetworkFee() + direction;
            if (fixedFee < 0) {
                fixedFee = 0;
            } else if (fixedFee > 1000) {
                fixedFee = 1000;
            }
            Storage.setValue("tibber_network_fixed_ore", fixedFee);
        } else if (feeOption == 3) {
            var variableFee = _priceCache.getVariableNetworkFee() + direction;
            if (variableFee < 0) {
                variableFee = 0;
            } else if (variableFee > 100) {
                variableFee = 100;
            }
            Storage.setValue("tibber_network_variable_percent", variableFee);
        }
        WatchUi.requestUpdate();
        return true;
    }

    private function drawCenteredRow(dc, width, y, label, font) {
        dc.setColor(Theme.TEXT_PRIMARY, Theme.BACKGROUND);
        dc.drawText(width / 2, y, font, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawFeeOption(dc, width, top, option, label, value, isEnabled) {
        if (_selectedOption == option) {
            drawFocusLine(dc, top, FEE_ROW_HEIGHT);
        }

        var textColor = isEnabled ? Theme.TEXT_PRIMARY : Theme.TEXT_DISABLED;
        dc.setColor(textColor, Theme.BACKGROUND);
        dc.drawText(FEE_LABEL_X, top + FEE_ROW_HEIGHT / 2, _fontCaption, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(width - FEE_VALUE_RIGHT_INSET, top + FEE_ROW_HEIGHT / 2, _fontCaption, value + "  >", Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function getNetworkFeesIncluded() {
        return _widgetView.getCurrentPriceType().equals("TOTAL") && TibberCurrency.feesActive(_widgetView.getCurrentCurrency());
    }

    private function feesSupported() {
        return TibberCurrency.feesSupported(_widgetView.getCurrentCurrency());
    }

    private function getOptionOrder() as Array<Number> {
        return feesSupported() ? [4, 0, 1, 2, 3, 5] : [4, 0];
    }

    private function drawResolutionControl(dc, width, top) {
        dc.setColor(Theme.TEXT_SECONDARY, Theme.BACKGROUND);
        dc.drawText(FEE_LABEL_X, top - 10, _fontCaption, str(Rez.Strings.PriceInterval), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (_selectedOption == 4) {
            drawFocusLine(dc, top + (RESOLUTION_ROW_HEIGHT - OPTION_ROW_HEIGHT) / 2, OPTION_ROW_HEIGHT);
        }
        var selectedIndex = _widgetView.getCurrentPriceResolution().equals("QUARTER_HOURLY") ? 0 : 1;
        _resolutionControl.draw(
            dc,
            SELECTION_SIDE_INSET,
            top,
            width - SELECTION_SIDE_INSET * 2,
            RESOLUTION_ROW_HEIGHT,
            str(Rez.Strings.ResolutionQuarterHour),
            str(Rez.Strings.ResolutionHour),
            selectedIndex,
            _fontOption
        );
    }

    private function drawFocusLine(dc, top, height) {
        dc.setColor(Theme.FOCUS, Theme.BACKGROUND);
        dc.setPenWidth(Theme.FOCUS_BAR_WIDTH);
        dc.drawLine(FOCUS_LINE_X, top + Theme.FOCUS_BAR_INSET, FOCUS_LINE_X, top + height - Theme.FOCUS_BAR_INSET);
        dc.setPenWidth(1);
    }

    private function setResolutionForIndex(selectedIndex) {
        _widgetView.setCurrentPriceResolution(selectedIndex == 0 ? "QUARTER_HOURLY" : "HOURLY");
        WatchUi.requestUpdate();
    }

    private function getContentHeight() {
        var lastOption = _optionOrder[_optionOrder.size() - 1] == 5 ? 5 : 0;
        var lastHeight = getOptionHeight(lastOption);
        var bottomPadding = (_screenHeight - lastHeight) / 2;
        var contentHeight = getListTop() + getOptionTop(lastOption) + lastHeight + bottomPadding;
        var versionBottom = getListTop() + getVersionCenter() + OPTION_ROW_HEIGHT / 2 +
            (_buildTime != null ? _captionHeight : 0);
        return contentHeight > versionBottom ? contentHeight : versionBottom;
    }

    private function getListTop() {
        return (_screenHeight - RESOLUTION_ROW_HEIGHT) / 2;
    }

    private function getPriceRowTop() {
        return RESOLUTION_ROW_HEIGHT + SECTION_GAP;
    }

    private function getResolutionRowTop() {
        return 0;
    }

    private function getOptionTop(option) {
        if (option == 4) {
            return getResolutionRowTop();
        }
        var rowIndex = option == 5 ? 4 : option;
        return getPriceRowTop() + rowIndex * (OPTION_ROW_HEIGHT + SECTION_GAP);
    }

    private function getOptionHeight(option) {
        return option == 4 ? RESOLUTION_ROW_HEIGHT : (option == 2 || option == 3 ? FEE_ROW_HEIGHT : OPTION_ROW_HEIGHT);
    }

    private function scrollSelectionIntoView() {
        _scrollOffset = getListTop() + getOptionTop(_selectedOption) +
            getOptionHeight(_selectedOption) / 2 - _screenHeight / 2;
        clampScrollOffset();
    }

    private function clampScrollOffset() {
        var maximumScroll = getContentHeight() - _screenHeight;
        if (maximumScroll < 0) {
            maximumScroll = 0;
        }
        if (_scrollOffset < 0) {
            _scrollOffset = 0;
        } else         if (_scrollOffset > maximumScroll) {
            _scrollOffset = maximumScroll;
        }
    }

    private function str(resource) {
        return WatchUi.loadResource(resource) as String;
    }
}