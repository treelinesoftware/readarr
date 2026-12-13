using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using NLog;
using NzbDrone.Common.Http;
using NzbDrone.Common.Serializer;

namespace NzbDrone.Core.Update
{
    public interface IUpdatePackageProvider
    {
        UpdatePackage GetLatestUpdate(string branch, Version currentVersion);
        List<UpdatePackage> GetRecentUpdates(string branch, Version currentVersion);
    }

    // Custom build: updates come from this fork's GitHub releases instead of readarr.servarr.com.
    // Release tags look like v1.0.2-custom; assets are Readarr.<rid>.tar.gz.
    public class UpdatePackageProvider : IUpdatePackageProvider
    {
        public const string ReleasesUrl = "https://api.github.com/repos/treelinesoftware/readarr/releases";

        private static readonly Regex TagVersionRegex = new Regex(@"^v?(?<version>\d+(\.\d+){1,3})", RegexOptions.Compiled);

        private readonly IHttpClient _httpClient;
        private readonly Logger _logger;

        public UpdatePackageProvider(IHttpClient httpClient, Logger logger)
        {
            _httpClient = httpClient;
            _logger = logger;
        }

        public UpdatePackage GetLatestUpdate(string branch, Version currentVersion)
        {
            return GetPackages(branch)
                .Where(p => p.Version > currentVersion)
                .OrderByDescending(p => p.Version)
                .FirstOrDefault();
        }

        public List<UpdatePackage> GetRecentUpdates(string branch, Version currentVersion)
        {
            return GetPackages(branch)
                .OrderByDescending(p => p.Version)
                .Take(10)
                .ToList();
        }

        private List<UpdatePackage> GetPackages(string branch)
        {
            var request = new HttpRequestBuilder(ReleasesUrl)
                .Accept(HttpAccept.Json)
                .SetHeader("X-GitHub-Api-Version", "2022-11-28")
                .Build();

            var releases = Json.Deserialize<List<GitHubRelease>>(_httpClient.Get(request).Content);
            var assetName = $"Readarr.{GetRuntimeIdentifier()}.tar.gz";
            var packages = new List<UpdatePackage>();

            foreach (var release in releases.Where(r => !r.Draft && !r.Prerelease))
            {
                var match = TagVersionRegex.Match(release.TagName ?? "");
                var asset = release.Assets?.FirstOrDefault(a => a.Name == assetName);

                if (!match.Success || asset == null || asset.Digest == null || !asset.Digest.StartsWith("sha256:"))
                {
                    _logger.Debug("Skipping release {0}: no usable {1}", release.TagName, assetName);
                    continue;
                }

                packages.Add(new UpdatePackage
                {
                    Version = ToFullVersion(Version.Parse(match.Groups["version"].Value)),
                    ReleaseDate = release.PublishedAt,
                    FileName = asset.Name,
                    Url = asset.BrowserDownloadUrl,
                    Hash = asset.Digest.Substring("sha256:".Length),
                    Branch = branch,
                    Changes = ParseChanges(release.Body)
                });
            }

            return packages;
        }

        private static UpdateChanges ParseChanges(string body)
        {
            var changes = new UpdateChanges();

            if (string.IsNullOrWhiteSpace(body))
            {
                return changes;
            }

            // Each non-empty line of the release notes becomes one entry. Lines starting with
            // "Fix" go under Fixed, the rest under New.
            foreach (var rawLine in body.Split('\n'))
            {
                var line = rawLine.Trim().TrimStart('-', '*').Trim();

                if (line.Length == 0)
                {
                    continue;
                }

                if (line.StartsWith("fix", StringComparison.OrdinalIgnoreCase))
                {
                    changes.Fixed.Add(line);
                }
                else
                {
                    changes.New.Add(line);
                }
            }

            return changes;
        }

        // Builds are stamped 1.0.2.0; a tag gives 1.0.2, which Version would not consider equal.
        private static Version ToFullVersion(Version version)
        {
            return new Version(version.Major, version.Minor, Math.Max(version.Build, 0), Math.Max(version.Revision, 0));
        }

        private static string GetRuntimeIdentifier()
        {
            return RuntimeInformation.OSArchitecture == Architecture.Arm64 ? "linux-arm64" : "linux-x64";
        }

        private class GitHubRelease
        {
            [JsonProperty("tag_name")]
            public string TagName { get; set; }

            [JsonProperty("body")]
            public string Body { get; set; }

            [JsonProperty("draft")]
            public bool Draft { get; set; }

            [JsonProperty("prerelease")]
            public bool Prerelease { get; set; }

            [JsonProperty("published_at")]
            public DateTime PublishedAt { get; set; }

            [JsonProperty("assets")]
            public List<GitHubAsset> Assets { get; set; }
        }

        private class GitHubAsset
        {
            [JsonProperty("name")]
            public string Name { get; set; }

            [JsonProperty("browser_download_url")]
            public string BrowserDownloadUrl { get; set; }

            [JsonProperty("digest")]
            public string Digest { get; set; }
        }
    }
}
