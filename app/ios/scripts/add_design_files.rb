#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Registers the iPhone-redesign files in wallApp.xcodeproj (objectVersion 56, so no
# synchronized folders — every new file must be listed in project.pbxproj).
# Idempotent: running it again changes nothing.
#
# Run from the repo root with the xcodeproj gem bundled in Homebrew CocoaPods:
#   GEM_HOME=$(ls -d /opt/homebrew/Cellar/cocoapods/*/libexec | tail -1) ruby app/ios/scripts/add_design_files.rb

require 'xcodeproj'

IOS_DIR = File.expand_path('..', __dir__)
REPO_DIR = File.expand_path('../..', IOS_DIR)
APP_TARGETS = %w[wallApp wallApp-dev].freeze
TEST_TARGET = 'wallAppTests'

# Swift sources compiled into both app targets (wallApp/UI/Design/).
DESIGN_SOURCES = %w[
  SSTheme.swift
  SSComponents.swift
  HeroRegistry.swift
  LaunchMarkView.swift
  EmptyFavoritesView.swift
  SavedToast.swift
  HowToSetSheet.swift
  LockPreviewOverlay.swift
  WallpaperInfoSheet.swift
  HeroTransition.swift
].freeze

# App sources ALSO compiled straight into wallAppTests. The test target cannot
# `@testable import wallApp`: on a case-insensitive disk the app module `wallApp`
# collides with the Kotlin framework `WallApp` ("cannot load module 'wallApp' as
# 'WallApp'"). So tests compile the few pure-UIKit files they need instead.
# Keep these free of Kotlin (`import WallApp`) and of other app types.
DESIGN_SOURCES_IN_TESTS = %w[
  SSTheme.swift
  HeroRegistry.swift
  HeroTransition.swift
].freeze

# Unit tests compiled into wallAppTests only.
TEST_SOURCES = %w[
  HeroRegistryTests.swift
  HeroTransitionTests.swift
].freeze

# Task 6: bundle files copied into both app bundles (Resources phase).
# Fonts: Compose reads `<id>.ttf` from the main bundle (Font.ios.kt); UIAppFonts lists them too.
FONT_FILES = %w[
  source_serif_regular.ttf
  source_serif_italic.ttf
].freeze
FONT_DIR = File.join(REPO_DIR, 'shared/data/resources/src/commonMain/resources/font')

# Welcome photos: Compose loads them via Res.drawable (compose-resources, synced by Gradle);
# they are also copied to the bundle root, like the other drawables, so Swift can use
# UIImage(named: "welcome_1.jpg").
PHOTO_FILES = %w[
  welcome_1.jpg
  welcome_2.jpg
  welcome_3.jpg
].freeze
PHOTO_DIR = File.join(REPO_DIR, 'shared/data/resources/src/commonMain/composeResources/drawable')

project_path = File.join(IOS_DIR, 'wallApp.xcodeproj')
project = Xcodeproj::Project.open(project_path)

puts "Targets: #{project.targets.map(&:name).join(', ')}"
targets = {}
(APP_TARGETS + [TEST_TARGET]).each do |name|
  targets[name] = project.targets.find { |t| t.name == name } or abort("Missing target #{name}")
end

$changes = 0

def find_group(parent, name)
  parent.children.find { |c| c.isa == 'PBXGroup' && (c.path == name || c.name == name) }
end

def ensure_group(parent, name)
  find_group(parent, name) || begin
    $changes += 1
    parent.new_group(name, name)
  end
end

def ensure_file(group, abs_path)
  abort("File not on disk: #{abs_path}") unless File.exist?(abs_path)
  existing = group.files.find { |f| f.real_path.to_s == abs_path }
  return existing if existing

  $changes += 1
  group.new_reference(abs_path)
end

def ensure_in_phase(phase, ref)
  return if phase.files_references.include?(ref)

  $changes += 1
  phase.add_file_reference(ref, true)
end

def require_group(project, subpath)
  project.main_group.find_subpath(subpath, false) or abort("Missing group #{subpath}")
end

# --- Task 5: design kit + stubs -------------------------------------------------
ui_group = require_group(project, 'wallApp/UI')
design_group = ensure_group(ui_group, 'Design')
DESIGN_SOURCES.each do |name|
  ref = ensure_file(design_group, File.join(IOS_DIR, 'wallApp/UI/Design', name))
  APP_TARGETS.each { |t| ensure_in_phase(targets[t].source_build_phase, ref) }
  ensure_in_phase(targets[TEST_TARGET].source_build_phase, ref) if DESIGN_SOURCES_IN_TESTS.include?(name)
end

tests_group = require_group(project, 'wallAppTests')
TEST_SOURCES.each do |name|
  ref = ensure_file(tests_group, File.join(IOS_DIR, 'wallAppTests', name))
  ensure_in_phase(targets[TEST_TARGET].source_build_phase, ref)
end

# --- Task 6: serif font + welcome photos -------------------------------------------
fonts_group = require_group(project, 'wallApp/fonts')
FONT_FILES.each do |name|
  ref = ensure_file(fonts_group, File.join(FONT_DIR, name))
  APP_TARGETS.each { |t| ensure_in_phase(targets[t].resources_build_phase, ref) }
end

resource_group = require_group(project, 'wallApp/Resource')
PHOTO_FILES.each do |name|
  ref = ensure_file(resource_group, File.join(PHOTO_DIR, name))
  APP_TARGETS.each { |t| ensure_in_phase(targets[t].resources_build_phase, ref) }
end

if $changes.zero?
  puts 'Already up to date.'
else
  project.save
  puts "Saved #{$changes} change(s) to #{project_path}"
end
