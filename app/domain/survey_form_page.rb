# frozen_string_literal: true

# One page of a printed survey form: its size in millimetres and the HandoutCanvas primitives on it. This is what
# star_systems/handout.svg.erb draws.
SurveyFormPage = Struct.new(:width, :height, :items)
