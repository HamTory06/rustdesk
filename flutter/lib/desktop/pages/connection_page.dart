// main window right pane

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/desktop/widgets/workspace.dart';

import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/widgets/popup_menu.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter_hbb/models/peer_model.dart';

import '../../common.dart';
import '../../common/formatter/id_formatter.dart';
import '../../common/widgets/peer_tab_page.dart';
import '../../common/widgets/autocomplete.dart';
import '../../models/platform_model.dart';
import '../../desktop/widgets/material_mod_popup_menu.dart' as mod_menu;

class OnlineStatusWidget extends StatefulWidget {
  const OnlineStatusWidget(
      {Key? key, this.onSvcStatusChanged, this.showGuide = true})
      : super(key: key);

  final VoidCallback? onSvcStatusChanged;
  final bool showGuide;

  @override
  State<OnlineStatusWidget> createState() => _OnlineStatusWidgetState();
}

/// State for the connection page.
class _OnlineStatusWidgetState extends State<OnlineStatusWidget> {
  final _svcStopped = Get.find<RxBool>(tag: 'stop-service');
  final _svcIsUsingPublicServer = true.obs;
  Timer? _updateTimer;

  double get em => 14.0;
  double? get height => bind.isIncomingOnly() ? null : em * 3;

  void onUsePublicServerGuide() {
    const url = "https://rustdesk.com/pricing";
    canLaunchUrlString(url).then((can) {
      if (can) {
        launchUrlString(url);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _updateTimer = periodic_immediate(Duration(seconds: 1), () async {
      updateStatus();
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isIncomingOnly = bind.isIncomingOnly();
    startServiceWidget() => Offstage(
          offstage: !_svcStopped.value,
          child: InkWell(
                  onTap: () async {
                    await start_service(true);
                  },
                  child: Text(translate("Start service"),
                      style: TextStyle(
                          decoration: TextDecoration.underline, fontSize: em)))
              .marginOnly(left: em),
        );

    setupServerWidget() => Flexible(
          child: Offstage(
            offstage: !(!_svcStopped.value &&
                stateGlobal.svcStatus.value == SvcStatus.ready &&
                _svcIsUsingPublicServer.value),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(', ', style: TextStyle(fontSize: em)),
                Flexible(
                  child: InkWell(
                    onTap: onUsePublicServerGuide,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            translate('setup_server_tip'),
                            style: TextStyle(
                                decoration: TextDecoration.underline,
                                fontSize: em),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),
        );

    basicWidget() => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              height: 8,
              width: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: _svcStopped.value ||
                        stateGlobal.svcStatus.value == SvcStatus.connecting
                    ? kColorWarn
                    : (stateGlobal.svcStatus.value == SvcStatus.ready
                        ? Color.fromARGB(255, 50, 190, 166)
                        : Color.fromARGB(255, 224, 79, 95)),
              ),
            ).marginSymmetric(horizontal: em),
            if (isIncomingOnly)
              SizedBox(width: 226, child: _buildConnStatusMsg())
            else
              Flexible(flex: 2, child: _buildConnStatusMsg()),
            // stop
            if (!isIncomingOnly && _svcStopped.value)
              Flexible(child: startServiceWidget()),
            // ready && public
            // No need to show the guide if is custom client.
            if (!isIncomingOnly && !_svcStopped.value && widget.showGuide)
              setupServerWidget(),
          ],
        );

    return Container(
      height: height,
      child: Obx(() => isIncomingOnly
          ? Column(
              children: [
                basicWidget(),
                Align(
                        child: startServiceWidget(),
                        alignment: Alignment.centerLeft)
                    .marginOnly(top: 2.0, left: 22.0),
              ],
            )
          : basicWidget()),
    ).paddingOnly(right: isIncomingOnly ? 8 : 0);
  }

  _buildConnStatusMsg() {
    widget.onSvcStatusChanged?.call();
    return Text(
      _svcStopped.value
          ? translate("Service is not running")
          : stateGlobal.svcStatus.value == SvcStatus.connecting
              ? translate("connecting_status")
              : stateGlobal.svcStatus.value == SvcStatus.notReady
                  ? translate("not_ready_status")
                  : translate('Ready'),
      style: TextStyle(fontSize: em),
      overflow: TextOverflow.ellipsis,
    );
  }

  updateStatus() async {
    final status =
        jsonDecode(await bind.mainGetConnectStatus()) as Map<String, dynamic>;
    final statusNum = status['status_num'] as int;
    if (statusNum == 0) {
      stateGlobal.svcStatus.value = SvcStatus.connecting;
    } else if (statusNum == -1) {
      stateGlobal.svcStatus.value = SvcStatus.notReady;
    } else if (statusNum == 1) {
      stateGlobal.svcStatus.value = SvcStatus.ready;
    } else {
      stateGlobal.svcStatus.value = SvcStatus.notReady;
    }
    _svcIsUsingPublicServer.value = await bind.mainIsUsingPublicServer();
    try {
      stateGlobal.videoConnCount.value = status['video_conn_count'] as int;
    } catch (_) {}
  }
}

/// Connection page for connecting to a remote peer.
class ConnectionPage extends StatefulWidget {
  const ConnectionPage(
      {Key? key,
      required this.tools,
      required this.showTools,
      required this.toggleTools})
      : super(key: key);
  final Widget tools;
  final bool showTools;
  final VoidCallback? toggleTools;

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

/// State for the connection page.
class _ConnectionPageState extends State<ConnectionPage>
    with SingleTickerProviderStateMixin, WindowListener {
  /// Controller for the id input bar.
  final _idController = IDTextEditingController();

  final RxBool _idInputFocused = false.obs;
  final FocusNode _idFocusNode = FocusNode();
  final TextEditingController _idEditingController = TextEditingController();

  bool isWindowMinimized = false;

  final AllPeersLoader _allPeersLoader = AllPeersLoader();

  // https://github.com/flutter/flutter/issues/157244
  Iterable<Peer> _autocompleteOpts = [];

  @override
  void initState() {
    super.initState();
    _selection.addListener(_selectDevice);
    _allPeersLoader.init(setState);
    _idFocusNode.addListener(onFocusChanged);
    if (_idController.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final lastRemoteId = await bind.mainGetLastRemoteId();
        if (mounted &&
            _idController.text.isEmpty &&
            lastRemoteId != _idController.id) {
          setState(() {
            _idController.id = lastRemoteId;
          });
        }
      });
    }
    Get.put<TextEditingController>(_idEditingController);
    Get.put<IDTextEditingController>(_idController);
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    _selection.dispose();
    _idController.dispose();
    windowManager.removeListener(this);
    _allPeersLoader.clear();
    _idFocusNode.removeListener(onFocusChanged);
    _idFocusNode.dispose();
    _idEditingController.dispose();
    if (Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    if (Get.isRegistered<TextEditingController>()) {
      Get.delete<TextEditingController>();
    }
    super.dispose();
  }

  @override
  void onWindowEvent(String eventName) {
    super.onWindowEvent(eventName);
    if (eventName == 'minimize') {
      isWindowMinimized = true;
    } else if (eventName == 'maximize' || eventName == 'restore') {
      if (isWindowMinimized && isWindows) {
        // windows can't update when minimized.
        Get.forceAppUpdate();
      }
      isWindowMinimized = false;
    }
  }

  @override
  void onWindowEnterFullScreen() {
    // Remove edge border by setting the value to zero.
    stateGlobal.resizeEdgeSize.value = 0;
  }

  @override
  void onWindowLeaveFullScreen() {
    // Restore edge border to default edge size.
    stateGlobal.resizeEdgeSize.value = stateGlobal.isMaximized.isTrue
        ? kMaximizeEdgeSize
        : windowResizeEdgeSize;
  }

  @override
  void onWindowClose() {
    super.onWindowClose();
    bind.mainOnMainWindowClose();
  }

  void onFocusChanged() {
    _idInputFocused.value = _idFocusNode.hasFocus;
    if (_idFocusNode.hasFocus) {
      if (_allPeersLoader.needLoad) {
        _allPeersLoader.getAllPeers();
      }

      final textLength = _idEditingController.value.text.length;
      // Select all to facilitate removing text, just following the behavior of address input of chrome.
      _idEditingController.selection =
          TextSelection(baseOffset: 0, extentOffset: textLength);
    }
  }

  final _selection = ValueNotifier<DeviceSummary?>(null);

  void _focusAddress() {
    _idFocusNode.requestFocus();
    _idEditingController.selection = TextSelection(
        baseOffset: 0, extentOffset: _idEditingController.text.length);
  }

  void _selectDevice() {
    final peer = _selection.value;
    if (peer == null) return;
    _idController.id = peer.id.replaceAll(' ', '');
    _idEditingController.text = _idController.text;
    _idFocusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PeerTabPage(
        workspace: WorkspaceControls(
      selection: _selection,
      focusAddress: _focusAddress,
      field: _buildRemoteIDTextField(context),
      actions: Row(mainAxisSize: MainAxisSize.min, children: [
        ExplorerButton(
            Icons.add_circle_outline, translate('Connect'), () => onConnect(),
            withLabel: true),
        const VerticalDivider(width: 12, indent: 11, endIndent: 11),
        ExplorerButton(Icons.folder_open_outlined, translate('Transfer file'),
            () => onConnect(isFileTransfer: true),
            withLabel: true),
        _connectionMenu(),
      ]),
      tools: widget.tools,
      settings: widget.toggleTools == null
          ? const SizedBox.shrink()
          : ExplorerNavItem(Icons.settings_outlined, translate('Settings'),
              widget.toggleTools,
              selected: widget.showTools),
      status: bind.isOutgoingOnly()
          ? const SizedBox.shrink()
          : OnlineStatusWidget(showGuide: widget.showTools),
      preview: ValueListenableBuilder<DeviceSummary?>(
          valueListenable: _selection,
          builder: (_, peer, __) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                        peer == null
                            ? Icons.view_sidebar_outlined
                            : Icons.desktop_windows_outlined,
                        size: 30,
                        color: peer == null
                            ? theme.hintColor
                            : theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(
                        peer?.name ??
                            (Localizations.localeOf(context).languageCode ==
                                    'ko'
                                ? '기기를 선택하세요.'
                                : 'Select a device'),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: peer == null ? 12 : 13,
                            color: peer == null ? theme.hintColor : null)),
                    if (peer != null) ...[
                      const SizedBox(height: 8),
                      SelectableText(peer.id,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 6),
                      Text(peer.platform, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 10),
                      Wrap(alignment: WrapAlignment.center, children: [
                        ExplorerButton(
                            Icons.copy_outlined, translate('Copy to clipboard'),
                            () async {
                          await Clipboard.setData(ClipboardData(text: peer.id));
                          if (mounted) showToast(translate('Copied'));
                        }),
                        ExplorerButton(Icons.desktop_windows_outlined,
                            translate('Connect'), () => onConnect()),
                        ExplorerButton(
                            Icons.folder_open_outlined,
                            translate('Transfer file'),
                            () => onConnect(isFileTransfer: true)),
                      ]),
                    ],
                  ]))),
    ));
  }

  /// Callback for the connect button.
  /// Connects to the selected peer.
  void onConnect(
      {bool isFileTransfer = false,
      bool isViewCamera = false,
      bool isTerminal = false,
      bool isTcpTunneling = false}) {
    final id = _idController.id;
    if (id.trim().isEmpty) {
      _focusAddress();
      return;
    }
    connect(context, id,
        isFileTransfer: isFileTransfer,
        isViewCamera: isViewCamera,
        isTerminal: isTerminal,
        isTcpTunneling: isTcpTunneling);
  }

  MenuEntrySubMenu<String> _requestApprovalMenu(BuildContext context) {
    MenuEntryButton<String> action(String title,
            {bool isFileTransfer = false,
            bool isViewCamera = false,
            bool isTerminal = false,
            bool isTcpTunneling = false}) =>
        MenuEntryButton<String>(
          childBuilder: (style) => Text(translate(title), style: style),
          proc: () => connect(context, _idController.id,
              loginMethod: 'request-approval',
              isFileTransfer: isFileTransfer,
              isViewCamera: isViewCamera,
              isTerminal: isTerminal,
              isTcpTunneling: isTcpTunneling),
          padding: EdgeInsets.symmetric(horizontal: kDesktopMenuPadding.left),
          dismissOnClicked: true,
        );

    return MenuEntrySubMenu<String>(
      text: translate('Request approval'),
      dismissParentOnCanceled: true,
      padding: EdgeInsets.symmetric(horizontal: kDesktopMenuPadding.left),
      arrowScale: MenuConfig.iconScale,
      entries: [
        action('Connect'),
        action('Transfer file', isFileTransfer: true),
        if (!isViewCameraMenuHidden())
          action('View camera', isViewCamera: true),
        if (!isTerminalMenuHidden())
          action('${translate('Terminal')} (beta)', isTerminal: true),
        if (isDesktop && !isTcpTunnelingMenuHidden())
          action('TCP tunneling', isTcpTunneling: true),
      ],
    );
  }

  /// UI for the remote ID TextField.
  /// Search for a peer.
  Widget _buildRemoteIDTextField(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: theme.dividerColor),
    );
    return RawAutocomplete<Peer>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text == '') {
          _autocompleteOpts = const Iterable<Peer>.empty();
        } else if (_allPeersLoader.peers.isEmpty &&
            !_allPeersLoader.isPeersLoaded) {
          Peer emptyPeer = Peer(
            id: '',
            username: '',
            hostname: '',
            alias: '',
            platform: '',
            tags: [],
            hash: '',
            password: '',
            forceAlwaysRelay: false,
            rdpPort: '',
            rdpUsername: '',
            loginName: '',
            device_group_name: '',
            note: '',
          );
          _autocompleteOpts = [emptyPeer];
        } else {
          String textWithoutSpaces = textEditingValue.text.replaceAll(" ", "");
          if (int.tryParse(textWithoutSpaces) != null) {
            textEditingValue = TextEditingValue(
              text: textWithoutSpaces,
              selection: textEditingValue.selection,
            );
          }
          String textToFind = textEditingValue.text.toLowerCase();
          _autocompleteOpts = _allPeersLoader.peers
              .where((peer) =>
                  peer.id.toLowerCase().contains(textToFind) ||
                  peer.username.toLowerCase().contains(textToFind) ||
                  peer.hostname.toLowerCase().contains(textToFind) ||
                  peer.alias.toLowerCase().contains(textToFind))
              .toList();
          _allPeersLoader.queryOnlines(_autocompleteOpts);
        }
        return _autocompleteOpts;
      },
      focusNode: _idFocusNode,
      textEditingController: _idEditingController,
      fieldViewBuilder: (
        BuildContext context,
        TextEditingController fieldTextEditingController,
        FocusNode fieldFocusNode,
        VoidCallback onFieldSubmitted,
      ) {
        updateTextAndPreserveSelection(
            fieldTextEditingController, _idController.text);
        return Obx(() => TextField(
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.visiblePassword,
              focusNode: fieldFocusNode,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
              ),
              maxLines: 1,
              cursorColor: Theme.of(context).textTheme.titleLarge?.color,
              decoration: InputDecoration(
                  filled: true,
                  fillColor: theme.scaffoldBackgroundColor,
                  isDense: true,
                  enabledBorder: outline,
                  focusedBorder: outline.copyWith(
                      borderSide:
                          BorderSide(color: colors.primary, width: 1.5)),
                  prefixIcon: const Padding(
                      padding: EdgeInsets.only(left: 12, right: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.home_outlined, size: 16),
                        SizedBox(width: 8),
                        Icon(Icons.chevron_right, size: 14)
                      ])),
                  suffixIconConstraints:
                      const BoxConstraints(minWidth: 36, maxHeight: 32),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: fieldTextEditingController,
                    builder: (_, value, __) =>
                        Row(mainAxisSize: MainAxisSize.min, children: [
                      if (value.text.isNotEmpty)
                        ExplorerButton(Icons.close, translate('Clear'), () {
                          _selection.value = null;
                          _idController.clear();
                          fieldTextEditingController.clear();
                          _focusAddress();
                        }),
                      ExplorerButton(Icons.arrow_forward, translate('Connect'),
                          () => onConnect()),
                    ]),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 36),
                  constraints: const BoxConstraints.tightFor(height: 36),
                  counterText: '',
                  hintText: _idInputFocused.value
                      ? null
                      : translate('Enter Remote ID'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9)),
              controller: fieldTextEditingController,
              inputFormatters: [IDTextInputFormatter()],
              onChanged: (v) {
                _selection.value = null;
                _idController.id = v;
              },
              onSubmitted: (_) {
                onConnect();
              },
            ).workaroundFreezeLinuxMint());
      },
      onSelected: (option) {
        setState(() {
          _selection.value = null;
          _idController.id = option.id;
          FocusScope.of(context).unfocus();
        });
      },
      optionsViewBuilder: (BuildContext context,
          AutocompleteOnSelected<Peer> onSelected, Iterable<Peer> options) {
        options = _autocompleteOpts;
        double maxHeight = options.length * 50;
        if (options.length == 1) {
          maxHeight = 52;
        } else if (options.length == 3) {
          maxHeight = 146;
        } else if (options.length == 4) {
          maxHeight = 193;
        }
        maxHeight = maxHeight.clamp(0, 200);

        return Align(
          alignment: Alignment.topLeft,
          child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 5,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Material(
                    elevation: 4,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: maxHeight,
                        maxWidth:
                            min(450.0, MediaQuery.sizeOf(context).width - 180),
                      ),
                      child: _allPeersLoader.peers.isEmpty &&
                              !_allPeersLoader.isPeersLoaded
                          ? Container(
                              height: 80,
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ))
                          : Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: ListView(
                                children: options
                                    .map((peer) => AutocompletePeerTile(
                                        onSelect: () => onSelected(peer),
                                        peer: peer))
                                    .toList(),
                              ),
                            ),
                    ),
                  ))),
        );
      },
    );
  }

  Widget _connectionMenu() => Builder(
      builder: (anchor) => IconButton(
            tooltip: translate('More'),
            icon: const Icon(Icons.more_horiz, size: 20),
            constraints: const BoxConstraints.tightFor(width: 32, height: 28),
            padding: EdgeInsets.zero,
            onPressed: () {
              final box = anchor.findRenderObject() as RenderBox;
              final overlay =
                  Overlay.of(anchor).context.findRenderObject() as RenderBox;
              final origin = box.localToGlobal(Offset(0, box.size.height),
                  ancestor: overlay);
              mod_menu.showMenu(
                context: context,
                position: RelativeRect.fromRect(
                    origin & Size(box.size.width, 0),
                    Offset.zero & overlay.size),
                items: [
                  if (!isViewCameraMenuHidden())
                    ('View camera', () => onConnect(isViewCamera: true)),
                  if (!isTerminalMenuHidden())
                    (
                      '${translate('Terminal')} (beta)',
                      () => onConnect(isTerminal: true)
                    ),
                  // `connect` routes this through the
                  // desktop path only; the peer card gates
                  // it the same way.
                  if (isDesktop && !isTcpTunnelingMenuHidden())
                    ('TCP tunneling', () => onConnect(isTcpTunneling: true)),
                ]
                    .map<MenuEntryBase<String>>((e) => MenuEntryButton<String>(
                          childBuilder: (TextStyle? style) => Text(
                            translate(e.$1),
                            style: style,
                          ),
                          proc: () => e.$2(),
                          padding: EdgeInsets.symmetric(
                              horizontal: kDesktopMenuPadding.left),
                          dismissOnClicked: true,
                        ))
                    .followedBy([
                      MenuEntryDivider<String>(),
                      _requestApprovalMenu(context),
                    ])
                    .map((e) => e.build(
                        context,
                        const MenuConfig(
                            commonColor: CustomPopupMenuTheme.commonColor,
                            height: CustomPopupMenuTheme.height,
                            dividerHeight: CustomPopupMenuTheme.dividerHeight)))
                    .expand((i) => i)
                    .toList(),
                elevation: 8,
              );
            },
          ));
}
