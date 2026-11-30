{
  unstable,
  config,
  data,
  ...
}:
{
  programs.waybar = {
    enable = true;
    # Pull Waybar from nixpkgs-unstable, but override to 0.16.0: the locked
    # nixpkgs still ships 0.15.0, whose workspace buttons send the legacy
    # `dispatch workspace N` IPC command that Hyprland 0.56 (Lua config)
    # rejects. 0.16.0 detects the Lua protocol and dispatches accordingly.
    package = unstable.waybar.overrideAttrs (old: {
      version = "0.16.0";
      src = unstable.fetchFromGitHub {
        owner = "Alexays";
        repo = "Waybar";
        tag = "0.16.0";
        hash = "sha256-mHBaRnquV9tSt8FuaAU9/HG7B8gditQX6p3NgwiLmMY=";
      };
      # 0.16.0 added a ModemManager module and changed the cava subproject pin.
      buildInputs = (old.buildInputs or [ ]) ++ [ unstable.modemmanager ];
      postUnpack = ''
        pushd "$sourceRoot"
        cp -R --no-preserve=mode,ownership ${
          unstable.fetchFromGitHub {
            owner = "LukashonakV";
            repo = "cava";
            rev = "8d6e963db9cd29c2b3b5a5df1e46bb65c410f9cc";
            hash = "sha256-tWY3D3sEVFDHJjO/enCu0lEobM1CF4vupavOHgIslnA=";
          }
        } subprojects/cava-8d6e963db9cd29c2b3b5a5df1e46bb65c410f9cc
        patchShebangs .
        popd
      '';
    });

    settings = {
      bar = {
        position = "bottom";
        height = 26;
        output = [
          "!Dell Inc. DELL U2415 7MT017CK0JAU"
          "eDP-1"
          "DP-2"
          "DP-3"
          "DP-4"
          "DP-5"
          "DP-6"
          "DP-7"
          "DP-8"
          "DP-9"
          "DP-10"
          "DP-11"
          "DP-12"
          "DP-13"
          "DP-14"
          "DP-15"
          "DP-16"
          "DP-17"
          "DP-18"
          "DP-19"
          "DP-20"
          "HDMI-A-1"
        ];
        modules-left = [
          "hyprland/workspaces"
          "custom/separator"
          "cpu"
          "custom/cpu-label"
          "custom/separator"
          "memory"
          "custom/memory-label"
          "custom/separator"
          "custom/weather"
        ];
        modules-center = [
          "custom/screen-record"
          "custom/dnd"
          "custom/caffeinate"
          "custom/lid-inhibit"
          "clock#date"
          "custom/separator"
          "clock#time"
          # separator built in to spotify-pause;
          # "custom/spotify-pause"
          # "custom/spotify"
          # "image#spotify-art"
        ];
        modules-right = [
          # TODO: figure out a way to make the tray separator go away when tray is empty
          "group/tray"
          # TODO: figure out if this or some kind of manual solution involving workspaces would be better for minimizing windows,,,, i probably want to make my own cause that seems fun
          # "taskbar" "custom/separator",

          "backlight"
          "custom/separator"
          "pulseaudio"
          "custom/audio-toggle"
          "custom/separator"
          "network"
          # "custom/separator"
          # "idle_inhibitor"
          "custom/separator"
          "custom/power-consumption"
          "custom/power-profile"
          "custom/separator"
          "battery"
        ];
        "custom/separator" = {
          format = "|";
          tooltip = false;
        };
        "hyprland/workspaces" = {
          "persistent-workspaces" = {
            "*" = 5;
          };
        };
        "custom/weather" = {
          # TODO: dont give away my location lol, not that i care or its hard to find
          exec = "curl -s 'wttr.in/Tirana?format=%C,%20%f' || echo 'ERR'";
          on-click = "notify_weather.sh";
          format = "Tirana - {}";
          interval = 900;
          max-length = 40;
          tooltip = true;
        };
        "custom/dnd" = {
          exec = "${data.configDirectory}/scripts/utilities/dnd-toggle.sh status";
          on-click = "${data.configDirectory}/scripts/utilities/dnd-toggle.sh";
          return-type = "json";
          interval = 60;
          signal = 10;
          hide-empty-text = true;
          tooltip = true;
        };
        "custom/caffeinate" = {
          exec = "${config.home.profileDirectory}/bin/caffeinate status";
          on-click = "${config.home.profileDirectory}/bin/caffeinate off";
          on-click-right = "${config.home.profileDirectory}/bin/caffeinate menu";
          return-type = "json";
          interval = 15;
          signal = 11;
          hide-empty-text = true;
          tooltip = true;
          exec-on-event = false;
        };
        "custom/lid-inhibit" = {
          exec = "${config.home.profileDirectory}/bin/lid-inhibit status";
          on-click = "${config.home.profileDirectory}/bin/lid-inhibit off";
          on-click-right = "${config.home.profileDirectory}/bin/lid-inhibit menu";
          return-type = "json";
          interval = 15;
          signal = 12;
          hide-empty-text = true;
          tooltip = true;
          exec-on-event = false;
        };
        "custom/screen-record" = {
          exec = "${data.configDirectory}/scripts/utilities/screen-record.sh status";
          return-type = "json";
          interval = 1;
          signal = 9;
          hide-empty-text = true;
          tooltip = true;
        };
        "clock#date" = {
          format = "{:%A, %B %d}";
          tooltip = true;
          tooltip-format = "{:%Y-%m-%d}";
        };
        "clock#time" = {
          format = "{:%I:%M %p}";
          tooltip = true;
          tooltip-format = "{:%H:%M:%S}";
        };
        # "custom/spotify-pause" = {
        #   exec = "${data.configDirectory}/scripts/music/get_paused.sh";
        #   on-click = "playerctl --player=spotify play-pause";
        #   tooltip = false;
        # };
        # "custom/spotify" = {
        #   exec = "${data.configDirectory}/scripts/music/get_playing.sh";
        #   on-click = "playerctl --player=spotify play-pause";
        #   tooltip = false;
        # };
        "group/tray" = {
          orientation = "horizontal";
          modules = [
            "tray"
            "custom/separator"
          ];
        };
        tray = {
          spacing = 9;
          show-passive-icons = true;
        };
        cpu = {
          format = "{usage}%";
        };
        "custom/cpu-label" = {
          format = "CPU";
          tooltip = false;
        };
        memory = {
          format = "{percentage}%";
        };
        "custom/memory-label" = {
          format = "MEM";
          tooltip = false;
        };
        backlight = {
          format = "⛭ {}";
        };

        # wireplumber = {
        #   format = "VOL {volume}";
        #   on-click = "hyprctl dispatch 'hl.dsp.exec_cmd(\"kitty pulsemixer\", { float = true, size = { \"monitor_w * 0.9\", \"monitor_h * 0.8\" }, move = { \"monitor_w * 0.05\", \"monitor_h * 0.1\" } })'";
        # };

        "pulseaudio" = {
          format = "{icon} {volume}%";
          format-muted = "{icon} {volume}% (M)";
          format-icons = {
            headphones = "☊";
            handsfree = "🕻";
            headset = "☊";
            phone = "📱";
            portable = "♫";
          };
          on-click = "${data.configDirectory}/scripts/audio/mute_toggle.sh";
          on-click-right = "hyprctl dispatch 'hl.dsp.exec_cmd(\"kitty pulsemixer\", { float = true, size = { \"monitor_w * 0.9\", \"monitor_h * 0.8\" }, move = { \"monitor_w * 0.05\", \"monitor_h * 0.1\" } })'";
          # EasyEffects volume is virtual; show the hardware sink instead
          ignored-sinks = [ "Easy Effects Sink" ];
          # min-length = 8;
        };

        "custom/audio-toggle" = {
          exec = "${data.configDirectory}/scripts/audio/get_sink_toggle.sh";
          on-click = "${data.configDirectory}/scripts/audio/toggle_sink.sh";
          interval = 10;
          tooltip = "Switch Audio Output";
        };

        network = {
          format-wifi = "ᯤ {essid}";
          format-disconnected = "ᯤ Disconnected";
          max-length = 10;
          tooltip = true;
          on-click = "vicinae vicinae://launch/@dagimg-dot/vicinae-extension-wifi-commander-0/scan-wifi";
          tooltip-format = "STR {signalStrength}";
        };

        idle_inhibitor = {
          format = "IDL {icon}";
          format-icons = {
            activated = "";
            deactivated = "";
          };
        };

        "custom/power-consumption" = {
          exec = "${data.configDirectory}/scripts/power/get_wattage.sh";
          on-click = "hyprctl dispatch 'hl.dsp.exec_cmd(\"kitty sudo powertop\", { float = true, size = { \"monitor_w * 0.9\", \"monitor_h * 0.8\" }, move = { \"monitor_w * 0.05\", \"monitor_h * 0.1\" } })'";
          format = "{}";
          interval = 10;
          tooltip = false;
        };

        "custom/power-profile" = {
          exec = "${data.configDirectory}/scripts/power/get_power_profile.sh";
          on-click = "${data.configDirectory}/scripts/power/cycle_power_profile.sh";
          format = " {}";
          interval = 10;
          # max-length = 4;
          tooltip = true;
          tooltip-format = "{}";
        };

        #  = {
        #   interval = 5;
        #   states = {
        #     warning = 30;
        #     critical = 15;
        #     dead = 5;
        #   };
        #   format = "BAT {capacity}%";
        # };
        battery = {
          interval = 60;
          states = {
            warning = 30;
            critical = 15;
            dead = 10;
          };
          format = "⚡︎ {capacity}%";
        };
      };
    };
    style = ''
                  /* required to set the bar height less than 34 */
            			* {
            					padding: 0;
            					margin: 0;
            					background-color: transparent;
            					transition-property: background-color;
            					transition-duration: .5s;
            					border-radius: 0px;
            					opacity: 1;
                      font-family: "Geist", monospace;
                      font-weight: 400;
            			}

                  /* correct text placement/baseline */
                  .modules-left, .modules-center, .modules-right { margin-bottom: -2px; }

                  /* pad modules from screen border */
                  .modules-left  { margin-left:  0px; }
                  .modules-right { margin-right: 7px; }

                  window#waybar {
            				background-color: transparent;
            				transition-property: background-color;
            				transition-duration: .5s;
            				border-radius: 0px;
                  }

                  #custom-separator {
                  	margin-bottom: 2px;
                  	padding-left: 6px;
                  	padding-right: 6px;
                    opacity: 0.5;
                  }

                  #custom-dnd {
                    font-size: 10pt;
                    padding-right: 2px;
                    margin-bottom: 1px;
                    color: inherit;
                  }

                  #custom-dnd.dnd-off {
                    opacity: 0.35;
                  }

                  #custom-dnd.dnd-on {
	                  font-size: 9pt;
	                  margin-top: 3px;
	                  opacity: 0.7;
                  }

                  #custom-caffeinate, #custom-lid-inhibit {
                    font-size: 12px;
                    padding: 0 4px;
                    margin: 0 2px;
                    opacity: 0.85;
                  }

                  #custom-caffeinate:hover, #custom-lid-inhibit:hover {
                    background-color: rgba(127, 127, 127, 0.15);
                    opacity: 1;
                  }

                  #custom-screen-record {
                    color: #e64553;
                    font-size: 8pt;
                    padding-right: 3px;
                    margin-bottom: 1px;
                  }

                  #custom-spotify-pause {
                  	margin-bottom: 2px;
                  	padding-left: 6px;
                  	padding-right: 6px;
                  }

                  #custom-power-profile, #custom-memory-label, #custom-cpu-label {
                    font-size: 9pt;
                    margin-top: 3px;
                    opacity: 0.7;
                  }

                  #custom-audio-toggle {
      							margin-left: 2px;
      							font-size: 12pt;
      	           	background-color: rgba(255, 255, 255, 0.05);
      							padding: 0px 8px 0px 8px;
                  }

                  #pulseaudio.muted {
                    opacity: 0.5;
                  }

                  tooltip {
                  	border: 1px solid #565656;
                    background-color: rgb(41, 41, 41);
                    color: #cdd6f4;
                    font-size: 12pt;
                    font-family: "Geist", monospace;
                  }

                  tooltip label {
                  	font-family: "Geist", monospace;
                  	font-size: 10pt;
                  }

                  #workspaces button {
                  	padding: 0 3px;
                    font-weight: 400;
                  }

                  #workspaces button.active {
                  	background: rgba(255, 255, 255, 0.1);
                  }

                  #workspaces button:hover {
                  	background: rgba(255, 255, 255, 0.07);
                  }

                  #tray menu {
                  	font-family: "Geist", monospace;
                    font-weight: 400;
                  	font-size: 15pt;
                    background-color: rgb(41, 41, 41);
                  }

                  @keyframes blinking {
                  	50% {
                  		opacity: .3;
                  	}
                  }

                  #battery.dead {
                    background: red;
                    color: white;
                    border-radius: 0px;
                    padding: 0px 5px;
                  	animation: blinking .6s ease infinite;
                  }
    '';
  };
}
