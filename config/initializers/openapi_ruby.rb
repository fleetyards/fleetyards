# frozen_string_literal: true

OpenapiRuby.configure do |config|
  config.schemas = {
    "v1/schema" => {
      openapi_version: "3.1.0",
      info: {
        title: "FleetYards.net API",
        version: "v1",
        license: {
          name: "GNU General Public License v3.0",
          url: "https://github.com/fleetyards/fleetyards/blob/main/LICENSE"
        },
        "x-logo": {
          url: "https://fleetyards.net/docs/logo.png",
          altText: "FleetYards.net logo"
        }
      },
      servers: [
        {url: API_ENDPOINT, description: "Dev Server"},
        {url: "https://api.fleetyards.net/v1", description: "Production Server"},
        {url: "https://api.fleetyards.dev/v1", description: "Staging Server"}
      ],
      security: [],
      component_scope: :v1,
      prefix: URI.parse(API_ENDPOINT).path
    },
    "admin/v1/schema" => {
      openapi_version: "3.1.0",
      info: {
        title: "FleetYards.net Command API",
        version: "v1",
        license: {
          name: "GNU General Public License v3.0",
          url: "https://github.com/fleetyards/fleetyards/blob/main/LICENSE"
        },
        "x-logo": {
          url: "https://fleetyards.net/docs/logo.png",
          altText: "FleetYards.net logo"
        }
      },
      servers: [
        {url: ADMIN_API_ENDPOINT, description: "Dev Server"},
        {url: "http://admin.fleetyards.test/api/v1", description: "Production Server"},
        {url: "https://admin.fleetyards.dev/api/v1", description: "Staging Server"}
      ],
      # Either works: a signed-in admin session, or an admin API token.
      security: [
        {SessionCookie: []},
        {BearerAuth: []}
      ],
      component_scope: :admin,
      prefix: URI.parse(ADMIN_API_ENDPOINT).path
    },
    "oauth/v1/schema" => {
      openapi_version: "3.1.0",
      info: {
        title: "FleetYards.net OAuth API",
        version: "v1",
        license: {
          name: "GNU General Public License v3.0",
          url: "https://github.com/fleetyards/fleetyards/blob/main/LICENSE"
        }
      },
      servers: [
        {url: OAUTH_ENDPOINT, description: "Dev Server"},
        {url: "https://fleetyards.net/oauth", description: "Production Server"},
        {url: "https://fleetyards.dev/oauth", description: "Staging Server"}
      ],
      security: [],
      component_scope: :oauth
    }
  }

  config.component_paths = ["app/api_components"]
  # The REST entries must stay bare symbols. The Loader only sets
  # _component_scopes_explicitly_set on its array branch, and that omission is
  # the only thing keeping the deliberate cross-scope name shadowing
  # (Admin/Shared `Component`, v1/Shared `BarChartStats`) from tripping the
  # registry's duplicate check.
  config.component_scope_paths = {
    "v1" => :v1,
    "admin/v1" => :admin,
    "oauth/v1" => :oauth,
    "shared/v1" => [:v1, :admin],
    "cable/v1" => :cable
  }

  config.camelize_keys = false
  config.schema_output_format = :yaml
  config.schema_output_dir = "swagger"

  config.request_validation = :enabled
  config.response_validation = :disabled
  config.strict_reference_validation = :warn_only

  config.test_request_validation = false
end

# Component classes referenced from integration specs register when those
# specs load. Parameter components therefore used to move within the top-level
# `components` mapping with test load order, which differed on Linux and macOS.
# Keep Ruby class references and normalize only the category order when the
# document is serialized.
module OpenapiRuby
  module Core
    module StableComponentCategoryOrder
      ORDER = %w[
        schemas
        securitySchemes
        parameters
        responses
        requestBodies
        headers
        examples
        links
        callbacks
      ].freeze

      def to_h
        super.tap do |document|
          components = document["components"]
          next unless components

          document["components"] = components.sort_by do |name, _|
            [ORDER.index(name) || ORDER.length, name]
          end.to_h
        end
      end
    end

    Document.prepend(StableComponentCategoryOrder)
  end
end

# `Api::BaseController` honours `scDataSource` on every action, so the public
# schema declares it on every path rather than in each of its integration tests.
module OpenapiRuby
  module Generator
    module ScDataSourceOnEveryPath
      REFERENCE = {"$ref" => "#/components/parameters/ScDataSourceParameter"}.freeze

      def build_document
        super.tap do |document|
          next unless @schema_name.to_s == "v1/schema"

          document.data["paths"].each_value do |path_item|
            (path_item["parameters"] ||= []) << REFERENCE.dup
          end
        end
      end
    end

    SchemaWriter.prepend(ScDataSourceOnEveryPath)
  end
end
