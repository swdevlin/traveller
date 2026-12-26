require 'test_helper'

class CitiesControllerTest < AuthenticatedIntegrationTest
  setup do
    @stellar_object = stellar_objects(:two)
    @city = cities(:one)
  end

  test 'should get new' do
    get new_stellar_object_city_url(@stellar_object)
    assert_response :success
  end

  test 'should create city' do
    assert_difference('City.count') do
      post stellar_object_cities_url(@stellar_object), params: {
        city: { name: 'Newtown', population: 42_000, city_type: 'Ar', capital_designation: 'Cw' }
      }
    end

    city = City.last
    assert_equal @stellar_object, city.stellar_object
    assert_equal 'Ar', city.city_type
    assert_equal 'Cw', city.capital_designation
  end

  test 'should not create city with invalid city_type' do
    assert_no_difference('City.count') do
      post stellar_object_cities_url(@stellar_object), params: {
        city: { name: 'Newtown', population: 42_000, city_type: 'Zz' }
      }
    end

    assert_response :unprocessable_entity
  end

  test 'should get edit' do
    get edit_city_url(@city)
    assert_response :success
  end

  test 'should update city' do
    patch city_url(@city), params: { city: { city_type: 'Ub', capital_designation: 'Cn' } }

    @city.reload
    assert_equal 'Ub', @city.city_type
    assert_equal 'Cn', @city.capital_designation
  end

  test 'changing the cities of a mapped world shows that its map is out of date' do
    @city.stellar_object.store_map('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="5" height="5"/></svg>')

    patch city_url(@city), params: { city: { name: 'Renamed' } }, as: :turbo_stream

    assert_response :success
    assert_includes response.body, 'have changed since the map was generated'
  end

  test 'should destroy city' do
    assert_difference('City.count', -1) do
      delete city_url(@city)
    end
  end

  test 'index renders the requested page of the cities table' do
    add_cities(@stellar_object, 12)

    get stellar_object_cities_url(@stellar_object, cities_page: 2), headers: { 'Turbo-Frame' => 'cities-table' }

    assert_response :success
    assert_select 'turbo-frame#cities-table nav a[href*=?]', stellar_object_cities_path(@stellar_object, cities_page: 1)
  end

  test 'cities table pagination links point at the cities endpoint after an edit' do
    city = add_cities(@stellar_object, 12).first

    patch city_url(city), params: { city: { name: 'Edited' } }, as: :turbo_stream

    assert_select 'nav a[href*=?]', stellar_object_cities_path(@stellar_object, cities_page: 2)
  end

  test 'editing a city keeps the cities table on the same page' do
    cities = add_cities(@stellar_object, 12)
    last_on_page_two = cities.first

    get edit_city_url(last_on_page_two, cities_page: 2)
    assert_select 'input[type=hidden][name=cities_page][value="2"]'

    patch city_url(last_on_page_two), params: { city: { name: 'Edited' }, cities_page: 2 }, as: :turbo_stream

    assert_select 'tbody td', text: 'Edited'
  end

  test 'deleting the only city on the last page shows the page before' do
    cities = add_cities(@stellar_object, 11)

    delete city_url(cities.first), params: { cities_page: 2 }, as: :turbo_stream

    assert_select 'tbody tr', 10
  end

  private
    # Replaces the object's cities with ones of ascending population, so the first is listed last.
    def add_cities(stellar_object, count)
      City.where(stellar_object: stellar_object).delete_all
      Array.new(count) { |i| stellar_object.cities.create!(name: "Pagination #{i}", population: 1 + i) }
    end
end
