# frozen_string_literal: true

require "test_helper"

class SchemaTest < ActiveSupport::TestCase
  test "the query statistics stay out of db/schema.rb" do
    create_category
    ActiveRecord::Base.connection.execute("ANALYZE")
    schema = StringIO.new
    ActiveRecord::SchemaDumper.dump(ActiveRecord::Base.connection_pool, schema)

    assert_includes schema.string, 'create_table "recipes"'
    assert_no_match(/sqlite_stat|Could not dump/, schema.string)
  end
end
