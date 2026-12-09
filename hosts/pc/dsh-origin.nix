{
  config,
  lib,
  pkgs,
  ...
}:
let
  hostname = "dsh.karldk.net";
  accessHost = "krimax.cloudflareaccess.com";
  accessIssuer = "https://${accessHost}";
  credential = "origin.key";
  tlsKey = "/run/credentials/envoy.service/${credential}";
  envoyConfig = (pkgs.formats.json { }).generate "envoy.json" config.services.envoy.settings;

  cloudflareIPv4 = [
    "173.245.48.0/20"
    "103.21.244.0/22"
    "103.22.200.0/22"
    "103.31.4.0/22"
    "141.101.64.0/18"
    "108.162.192.0/18"
    "190.93.240.0/20"
    "188.114.96.0/20"
    "197.234.240.0/22"
    "198.41.128.0/17"
    "162.158.0.0/15"
    "104.16.0.0/13"
    "104.24.0.0/14"
    "172.64.0.0/13"
    "131.0.72.0/22"
  ];
  cidr =
    value:
    let
      parts = lib.splitString "/" value;
    in
    {
      address_prefix = builtins.elemAt parts 0;
      prefix_len = lib.toInt (builtins.elemAt parts 1);
    };
  socket = address: port_value: { socket_address = { inherit address port_value; }; };
  cluster = name: type: connect_timeout: address: port: {
    inherit name type connect_timeout;
    load_assignment = {
      cluster_name = name;
      endpoints = [ { lb_endpoints = [ { endpoint.address = socket address port; } ]; } ];
    };
  };
in
{
  sops.secrets.dsh-origin-key = {
    sopsFile = ../../secrets/dsh-origin.yaml;
    format = "yaml";
    key = "data";
    owner = "root";
    mode = "0400";
    restartUnits = [ "envoy.service" ];
  };

  # Cloudflare приходит на origin через проброс порта роутера на LAN.
  networking.firewall.interfaces.enp6s0.allowedTCPPorts = [ 443 ];

  services.envoy = {
    enable = true;
    package = pkgs.envoy-bin;
    requireValidConfig = false;
    settings.static_resources = {
      listeners = [
        {
          name = "dsh_origin";
          address = socket "192.168.1.250" 443;
          filter_chains = [
            {
              filter_chain_match.direct_source_prefix_ranges = map cidr cloudflareIPv4;
              transport_socket = {
                name = "envoy.transport_sockets.tls";
                typed_config = {
                  "@type" = "type.googleapis.com/envoy.extensions.transport_sockets.tls.v3.DownstreamTlsContext";
                  common_tls_context = {
                    tls_params.tls_minimum_protocol_version = "TLSv1_2";
                    alpn_protocols = [ "http/1.1" ];
                    tls_certificates = [
                      {
                        certificate_chain.filename = "${./dsh-origin-cert.pem}";
                        private_key.filename = tlsKey;
                      }
                    ];
                  };
                };
              };
              filters = [
                {
                  name = "envoy.filters.network.http_connection_manager";
                  typed_config = {
                    "@type" =
                      "type.googleapis.com/envoy.extensions.filters.network.http_connection_manager.v3.HttpConnectionManager";
                    stat_prefix = "dsh_origin";
                    codec_type = "HTTP1";
                    use_remote_address = true;
                    request_headers_timeout = "15s";
                    upgrade_configs = [ { upgrade_type = "websocket"; } ];
                    route_config = {
                      name = "dsh_only";
                      virtual_hosts = [
                        {
                          name = "dsh";
                          domains = [
                            hostname
                            "${hostname}:443"
                          ];
                          routes = [
                            {
                              match.prefix = "/";
                              route = {
                                cluster = "dsh";
                                timeout = "0s";
                              };
                              response_headers_to_add = [
                                {
                                  header = {
                                    key = "cache-control";
                                    value = "private, no-store";
                                  };
                                  append_action = "OVERWRITE_IF_EXISTS_OR_ADD";
                                }
                              ];
                            }
                          ];
                        }
                      ];
                    };
                    http_filters = [
                      {
                        name = "envoy.filters.http.jwt_authn";
                        typed_config = {
                          "@type" = "type.googleapis.com/envoy.extensions.filters.http.jwt_authn.v3.JwtAuthentication";
                          providers.dsh_access = {
                            issuer = accessIssuer;
                            audiences = [ "990c3db3e90b5922ae32f960041aa868b83ae036aec41be51667fd07ceb18994" ];
                            require_expiration = true;
                            from_headers = [ { name = "Cf-Access-Jwt-Assertion"; } ];
                            payload_in_metadata = "access_claims";
                            forward = false;
                            remote_jwks = {
                              http_uri = {
                                uri = "${accessIssuer}/cdn-cgi/access/certs";
                                cluster = "access_jwks";
                                timeout = "5s";
                              };
                              cache_duration = "300s";
                            };
                          };
                          rules = [
                            {
                              match.prefix = "/";
                              requires.provider_name = "dsh_access";
                            }
                          ];
                        };
                      }
                      {
                        name = "envoy.filters.http.rbac";
                        typed_config = {
                          "@type" = "type.googleapis.com/envoy.extensions.filters.http.rbac.v3.RBAC";
                          rules = {
                            action = "ALLOW";
                            policies.dsh_owner = {
                              permissions = [ { any = true; } ];
                              principals = [
                                {
                                  sourced_metadata = {
                                    metadata_source = "DYNAMIC";
                                    metadata_matcher = {
                                      filter = "envoy.filters.http.jwt_authn";
                                      path = [
                                        { key = "access_claims"; }
                                        { key = "email"; }
                                      ];
                                      value.string_match.exact = "krimax298@gmail.com";
                                    };
                                  };
                                }
                              ];
                            };
                          };
                        };
                      }
                      {
                        name = "envoy.filters.http.router";
                        typed_config."@type" = "type.googleapis.com/envoy.extensions.filters.http.router.v3.Router";
                      }
                    ];
                  };
                }
              ];
            }
          ];
        }
      ];
      clusters = [
        (cluster "dsh" "STATIC" "3s" "127.0.0.1" 3180)
        (
          (cluster "access_jwks" "STRICT_DNS" "5s" accessHost 443)
          // {
            transport_socket = {
              name = "envoy.transport_sockets.tls";
              typed_config = {
                "@type" = "type.googleapis.com/envoy.extensions.transport_sockets.tls.v3.UpstreamTlsContext";
                sni = accessHost;
                auto_sni_san_validation = true;
                common_tls_context.validation_context.trusted_ca.filename = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
              };
            };
          }
        )
      ];
    };
  };

  systemd.services.envoy = {
    after = lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";
    requires = lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";
    serviceConfig = {
      LoadCredential = [ "${credential}:${config.sops.secrets.dsh-origin-key.path}" ];
      ExecStartPre = "${config.services.envoy.package}/bin/envoy --log-level error --mode validate -c ${envoyConfig}";
      NoNewPrivileges = true;
      Restart = lib.mkForce "on-failure";
      RestartSec = "5s";
    };
  };
}
