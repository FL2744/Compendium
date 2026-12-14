import XCTest
@testable import Compendium

final class GenerationTests: XCTestCase {
 func testAllRemainingRemovesBatchLimit() {
  XCTAssertEqual(GenerationRequest.arguments(command:"build",batch:5,allRemaining:true,retrySkipped:true), ["build","--retry-skipped"])
 }
 func testBatchAndSelectedArticleStayScoped() {
  XCTAssertEqual(GenerationRequest.arguments(command:"build",batch:5,allRemaining:false,retrySkipped:false), ["build","--limit","5"])
  XCTAssertEqual(GenerationRequest.arguments(command:"generate",batch:5,allRemaining:true,retrySkipped:false,entry:"e0003"), ["generate","--entry","e0003"])
 }
 func testLegacyARCProjectMigratesWithoutChangingContent() {
  var config = Config(); config.provider="VT ARC";config.model="gpt-oss-120b";config.subject="History"
  let migrated = config.forNativeApp()
  XCTAssertEqual(migrated.provider,"OpenAI");XCTAssertEqual(migrated.model,"gpt-6-luna");XCTAssertEqual(migrated.subject,"History")
 }
 func testOpenAIModelIsPreserved() {
  var config = Config();config.model="custom-model"
  XCTAssertEqual(config.forNativeApp().model,"custom-model")
 }
}
