# typed: false
# frozen_string_literal: true

# rmoriebricklayer -- reproducible data capsules for R. Its C++17 core is the
# fetch layer for the MORIE packages and links libcurl and zlib.
#
# The package is installed into this formula's keg under lib/R/<R x.y>/site-library,
# which `brew link` exposes in Homebrew R's site library
# ($(brew --prefix)/lib/R/<R x.y>/site-library), so `library(rmoriebricklayer)` works in
# Homebrew's R. Dependencies already in that library are reused. After a minor R
# upgrade (for example 4.6 to 4.7), run `brew reinstall rmoriebricklayer`.
# The `url` pins the signed release tag's archive so brew has a stable,
# checksummed download; livecheck tracks the live r-universe version.
class Rmoriebricklayer < Formula
  desc "Reproducible data capsules for R with SHA-256 provenance and fallback"
  homepage "https://rootcoder007.github.io/rmorie-bricklayer/"
  url "https://github.com/rootcoder007/rmorie-bricklayer/archive/refs/tags/v1.1.1.tar.gz"
  sha256 "70485aa119a188293ac864ac3741b050a1cec2fbc25a510301c34f370f8d6305"
  license "AGPL-3.0-only"
  head "https://github.com/rootcoder007/rmorie-bricklayer.git", branch: "main"

  livecheck do
    url "https://rootcoder007.r-universe.dev/api/packages/rmoriebricklayer"
    strategy :json do |json|
      json["Version"]
    end
  end

  depends_on "curl"
  depends_on "r"

  uses_from_macos "zlib"

  # A copy of rmoriebricklayer that install.packages() put in Homebrew R's site library (any R x.y)
  # is replaced when this formula links, instead of failing the link; files that belong
  # to another formula's keg are never touched. Same mechanism as python@3.x and pip.
  link_overwrite "lib/R/*/site-library/rmoriebricklayer/*"

  def r_site_library
    r_version = Formula["r"].version.major_minor
    "R/#{r_version}/site-library"
  end

  def install
    keg_lib = lib/r_site_library
    keg_lib.mkpath
    shared_lib = HOMEBREW_PREFIX/"lib"/r_site_library
    # Build the release source that Homebrew downloaded and checksummed. Sibling MORIE
    # packages come from their own formulas' kegs; any CRAN package still missing is
    # installed into this keg first.
    (buildpath/"install.R").write <<~R
      options(timeout = max(3600, getOption("timeout")))
      keg <- "#{keg_lib}"
      shared <- "#{shared_lib}"
      siblings <- character()
      .libPaths(c(keg, siblings[dir.exists(siblings)], if (dir.exists(shared)) shared))
      desc <- read.dcf("DESCRIPTION")
      fields <- intersect(c("Depends", "Imports", "LinkingTo"), colnames(desc))
      wanted <- unlist(strsplit(gsub("[(][^)]*[)]", "", desc[1, fields]), "[,[:space:]]+"))
      wanted <- setdiff(wanted[nzchar(wanted)], c("R", rownames(installed.packages(priority = "base"))))
      missing <- setdiff(wanted, rownames(installed.packages(lib.loc = .libPaths())))
      if (length(missing)) {
        install.packages(missing, repos = "https://cloud.r-project.org", lib = keg,
                         dependencies = c("Depends", "Imports", "LinkingTo"))
      }
      install.packages(".", repos = NULL, type = "source", lib = keg)
      got <- tryCatch(packageDescription("rmoriebricklayer", lib.loc = keg)$Version, error = function(e) NA)
      if (!identical(got, "#{version}")) stop("rmoriebricklayer #{version} did not install into the keg (found: ", got, ")")
    R
    system formula_opt_bin("r")/"R", "--vanilla", "--no-echo", "-f", buildpath/"install.R"
  end

  def caveats
    <<~EOS
      rmoriebricklayer is linked into Homebrew R's site library:
        #{HOMEBREW_PREFIX}/lib/#{r_site_library}
      A copy installed there earlier with install.packages() is replaced by this one.
      After a minor R upgrade (for example 4.6 to 4.7), run `brew reinstall rmoriebricklayer`.
    EOS
  end

  test do
    (testpath/"smoke.R").write <<~R
      library(rmoriebricklayer)
      cat("rmoriebricklayer", as.character(packageVersion("rmoriebricklayer")), "OK\\n")
    R
    assert_match "rmoriebricklayer #{version} OK", shell_output("#{formula_opt_bin("r")}/Rscript --vanilla #{testpath}/smoke.R")
  end
end
