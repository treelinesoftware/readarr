using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using FluentAssertions;
using Moq;
using NUnit.Framework;
using NzbDrone.Common.Cache;
using NzbDrone.Common.Http;
using NzbDrone.Common.Http.Dispatchers;
using NzbDrone.Test.Common;
using HttpClient = NzbDrone.Common.Http.HttpClient;

namespace NzbDrone.Common.Test.Http
{
    [TestFixture]
    public class HttpClientRedirectFixture : TestBase<HttpClient>
    {
        private List<Tuple<HttpMethod, bool>> _requests;

        [SetUp]
        public void SetUp()
        {
            _requests = new List<Tuple<HttpMethod, bool>>();

            Mocker.SetConstant<ICacheManager>(Mocker.Resolve<CacheManager>());
            Mocker.SetConstant<IEnumerable<IHttpRequestInterceptor>>(Array.Empty<IHttpRequestInterceptor>());
        }

        private void GivenRedirect(HttpStatusCode statusCode)
        {
            Mocker.GetMock<IHttpDispatcher>()
                .Setup(x => x.GetResponse(It.IsAny<HttpRequest>(), It.IsAny<CookieContainer>()))
                .Returns<HttpRequest, CookieContainer>((request, cookies) =>
                {
                    _requests.Add(Tuple.Create(request.Method, request.ContentData != null));

                    return _requests.Count == 1
                        ? new HttpResponse(request, new HttpHeader { { "Location", "/result?id=1" } }, "", statusCode)
                        : new HttpResponse(request, new HttpHeader(), "done");
                });
        }

        private HttpRequest GivenPost()
        {
            var request = new HttpRequest("https://localhost/bulk") { AllowAutoRedirect = true };
            request.Headers.ContentType = "application/json";
            request.SetContent("[1]");

            return request;
        }

        [Test]
        public void should_fetch_the_result_of_a_post_with_get_after_303()
        {
            GivenRedirect(HttpStatusCode.SeeOther);

            var response = Subject.Post(GivenPost());

            response.Content.Should().Be("done");
            response.Request.Url.FullUri.Should().Be("https://localhost/result?id=1");
            response.Request.Headers.ContentType.Should().BeNull();
            _requests.Should().Equal(Tuple.Create(HttpMethod.Post, true), Tuple.Create(HttpMethod.Get, false));
        }

        [Test]
        public void should_repeat_the_post_after_307()
        {
            GivenRedirect(HttpStatusCode.TemporaryRedirect);

            Subject.Post(GivenPost());

            _requests.Should().Equal(Tuple.Create(HttpMethod.Post, true), Tuple.Create(HttpMethod.Post, true));
        }
    }
}
