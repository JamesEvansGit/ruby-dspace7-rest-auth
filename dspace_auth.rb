#!/usr/bin/env ruby
# frozen_string_literal: true

require "httparty"
require "io/console"

CALL_DELAY = 10 # seconds between consecutive REST API calls

class DSpaceClient
  include HTTParty

  def initialize(base_url)
    self.class.base_uri(base_url)
    @last_call = nil
  end

  def get(path, options = {})
    rate_limit
    self.class.get(path, options)
  end

  def post(path, options = {})
    rate_limit
    self.class.post(path, options)
  end

  private

  def rate_limit
    if @last_call
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - @last_call
      if elapsed < CALL_DELAY
        wait = CALL_DELAY - elapsed
        printf "  (waiting %.1fs before next API call...)\n", wait
        sleep(wait)
      end
    end
    @last_call = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

def prompt_credentials
  puts "DSpace 7 REST API Authentication"
  puts "-" * 35
  print "Repository domain (e.g. demo.dspace.org): "
  domain = $stdin.gets.chomp.sub(%r{/+$}, "")
  print "Username: "
  username = $stdin.gets.chomp
  print "Password: "
  password = $stdin.noecho(&:gets).chomp
  puts
  [domain, username, password]
end

def build_base_url(domain)
  domain.start_with?("http://", "https://") ? "#{domain}/server" : "https://#{domain}/server"
end

def fetch_csrf(client)
  response = client.get("/api/authn/status")
  raise "CSRF fetch failed (HTTP #{response.code}): #{response.message}" unless response.success?

  # DSpace 7 sets the token in both a Set-Cookie and a response header.
  # We must replay the cookie on the login POST or the server rejects it as invalid.
  set_cookie  = Array(response.headers["set-cookie"]).join("; ")
  cookie_val  = set_cookie.match(/DSPACE-XSRF-COOKIE=([^;,\s]+)/i)&.captures&.first
  header_val  = response.headers["dspace-xsrf-token"] || response.headers["DSPACE-XSRF-TOKEN"]
  token       = cookie_val || header_val

  [token, cookie_val ? "DSPACE-XSRF-COOKIE=#{cookie_val}" : nil]
end

def authenticate(client, username, password)
  csrf_token, csrf_cookie = fetch_csrf(client)

  headers = { "Content-Type" => "application/x-www-form-urlencoded" }
  headers["X-XSRF-TOKEN"] = csrf_token if csrf_token
  headers["Cookie"]        = csrf_cookie if csrf_cookie

  response = client.post(
    "/api/authn/login",
    body: URI.encode_www_form("user" => username, "password" => password),
    headers: headers
  )

  unless response.success?
    raise "Authentication failed (HTTP #{response.code}): #{response.body || response.message}"
  end

  token = response.headers["Authorization"].to_s.delete_prefix("Bearer ").strip
  raise "No token returned — check credentials." if token.empty?

  token
end

def verify_session(client, token)
  response = client.get("/api/authn/status", headers: { "Authorization" => "Bearer #{token}" })
  raise "Session verification failed (HTTP #{response.code})" unless response.success?

  response.parsed_response
end

def print_result(token, status)
  eperson  = status.dig("_embedded", "eperson") || {}
  email     = eperson["email"] || "unknown"
  full_name = [eperson["firstName"], eperson["lastName"]].compact.join(" ")

  puts
  puts "Authentication successful"
  puts "=" * 50
  puts "JWT Token:\n  #{token}"
  puts
  puts "Session status:"
  puts "  Authenticated : #{status["authenticated"]}"
  puts "  Email         : #{email}"
  puts "  Name          : #{full_name}" unless full_name.empty?
  puts
  puts "To use this token in subsequent requests, add the header:"
  puts "  Authorization: Bearer #{token}"
end

begin
  domain, username, password = prompt_credentials
  base_url = build_base_url(domain)
  client   = DSpaceClient.new(base_url)

  puts "\nConnecting to #{base_url} ..."

  token  = authenticate(client, username, password)
  status = verify_session(client, token)

  print_result(token, status)
rescue RuntimeError => e
  warn "\nError: #{e.message}"
  exit 1
rescue SocketError, Errno::ECONNREFUSED => e
  warn "\nConnection error: #{e.message}"
  exit 1
end
